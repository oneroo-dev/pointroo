import AVFoundation
import CoreMedia
import Foundation
import Speech

/// On-device transcription of a finished recording with word time ranges.
/// macOS 26 and later: SpeechAnalyzer (Apple's newer on-device model, downloaded once).
/// macOS 14 and 15: SFSpeechRecognizer with on-device recognition only (no model download API; word timings are a bit less exact); joins every spoken part, since the engine starts fresh after each pause.
/// Builds made with Xcode older than 26 only have the older engine, also on macOS 26.
enum Transcriber {
    enum Failure: Error, CustomStringConvertible {
        case noLocale(String)
        case notAuthorized
        var description: String {
            switch self {
            case .noLocale(let id): return "no on-device speech model for \(id)"
            case .notAuthorized: return "speech recognition is not allowed: turn it on for Pointroo in System Settings, Privacy & Security, Speech Recognition"
            }
        }
    }

    /// True on macOS 14 and 15 (SFSpeechRecognizer: needs Speech Recognition permission, no model download). False on macOS 26 and later.
    static var usesOlderEngine: Bool {
        #if compiler(>=6.2)
        if #available(macOS 26, *) { return false }
        #endif
        return true
    }

    /// One recognized piece of speech, as the older engine reports it (a plain copy of SFTranscriptionSegment).
    struct RecognizedSegment: Equatable {
        var text: String
        var start: TimeInterval
        var duration: TimeInterval
    }

    /// Gathers what the older engine says, part by part. Since macOS 14 it starts a new transcription after each pause,
    /// so one result holds only the last spoken part. This keeps every part, in order, without doubles.
    struct UtteranceCollector {
        private struct Group {
            var segments: [RecognizedSegment]
            var originalFirstStart: TimeInterval
        }

        private var committed: [Group] = []
        private var current: [RecognizedSegment] = []

        /// How many spoken parts are kept so far (not counting the one still growing).
        var partCount: Int { committed.count }

        /// The part kept last (for the log line).
        var lastKeptPart: [RecognizedSegment] { committed.last?.segments ?? [] }

        /// Everything kept, in order, plus the part still growing (so an engine that errors at the end loses nothing).
        var segments: [RecognizedSegment] {
            var copy = self
            _ = copy.commit(current)
            return copy.committed.flatMap(\.segments)
        }

        /// A partial result (neither ended nor final) replaces the growing part.
        /// Exception: if the growing part has at least 3 words and the new partial has fewer than half as many,
        /// the engine started fresh without saying so (no metadata), so the growing part is kept first.
        /// An ended or final result keeps its part. Returns true when a new part was kept.
        @discardableResult
        mutating func add(_ segments: [RecognizedSegment], utteranceEnded: Bool, isFinal: Bool) -> Bool {
            guard !segments.isEmpty else { return false }
            guard utteranceEnded || isFinal else {
                var keptEarlier = false
                if current.count >= 3, segments.count * 2 < current.count {
                    keptEarlier = commit(current)
                }
                current = segments
                return keptEarlier
            }
            current = []
            return commit(segments)
        }

        private static func joinedText(_ segments: [RecognizedSegment]) -> String {
            segments.map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .joined(separator: " ")
        }

        private mutating func commit(_ group: [RecognizedSegment]) -> Bool {
            guard let first = group.first else { return false }
            let text = Self.joinedText(group)
            if let last = committed.last,
               Self.joinedText(last.segments) == text, last.originalFirstStart == first.start {
                return false
            }
            let committedText = Self.joinedText(committed.flatMap(\.segments))
            if !committedText.isEmpty, text == committedText || text.hasPrefix(committedText + " ") {
                committed = [Group(segments: group, originalFirstStart: first.start)]
                return true
            }
            var placed = group
            if let lastSegment = committed.last?.segments.last {
                let lastEnd = lastSegment.start + lastSegment.duration
                if first.start < lastEnd - 0.05 {
                    placed = group.map { RecognizedSegment(text: $0.text, start: $0.start + lastEnd, duration: $0.duration) }
                }
            }
            committed.append(Group(segments: placed, originalFirstStart: first.start))
            return true
        }
    }

    /// Holds one collector for the recognizer's callback, which runs on another thread.
    private final class LockedCollector: @unchecked Sendable {
        private let lock = NSLock()
        private var collector = UtteranceCollector()

        /// Returns the new part's number, word count and start when this result kept a new part.
        func add(_ segments: [RecognizedSegment], utteranceEnded: Bool, isFinal: Bool) -> (number: Int, words: Int, start: TimeInterval)? {
            lock.lock()
            defer { lock.unlock() }
            guard collector.add(segments, utteranceEnded: utteranceEnded, isFinal: isFinal) else { return nil }
            let kept = collector.lastKeptPart
            return (collector.partCount, kept.count, kept.first?.start ?? 0)
        }

        var segments: [RecognizedSegment] {
            lock.lock()
            defer { lock.unlock() }
            return collector.segments
        }

        var partCount: Int {
            lock.lock()
            defer { lock.unlock() }
            return collector.partCount
        }
    }

    /// Turns the older engine's segments into words: text trimmed, empty ones skipped, end = start + duration, order kept.
    static func words(fromSegments segments: [RecognizedSegment]) -> [Word] {
        segments.compactMap { segment in
            let text = segment.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return nil }
            return Word(text: text, start: round3(segment.start), end: round3(segment.start + segment.duration))
        }
    }

    /// The language: `defaults write dev.oneroodev.pointroo locale de-DE`, else the system's.
    static var wantedLocale: Locale {
        if let id = UserDefaults.standard.string(forKey: "locale"), !id.isEmpty { return Locale(identifier: id) }
        return Locale.current
    }

    /// Project names (and their aliases) the speech model should expect: live sessions and projects.json.
    static func projectHints() -> [String] {
        Projects.known().flatMap { [$0.name] + $0.aliases }.filter { !$0.isEmpty }
    }

    /// Lets each locale be claimed once, so the model download starts only once per locale in one app run.
    final class PrewarmGate: @unchecked Sendable {
        private let lock = NSLock()
        private var claimed: Set<String> = []
        private var current = SpeechState.checking
        /// Called (on any thread) each time the state changes.
        var onChange: (@Sendable (SpeechState) -> Void)?

        func claim(_ identifier: String) -> Bool {
            lock.lock()
            defer { lock.unlock() }
            return claimed.insert(identifier).inserted
        }

        /// Lets the locale be claimed again (the Retry button).
        func release(_ identifier: String) {
            lock.lock()
            claimed.remove(identifier)
            lock.unlock()
        }

        var state: SpeechState {
            lock.lock()
            defer { lock.unlock() }
            return current
        }

        func set(_ state: SpeechState) {
            lock.lock()
            let changed = current != state
            current = state
            let callback = onChange
            lock.unlock()
            if changed { callback?(state) }
        }
    }

    static let prewarmGate = PrewarmGate()

    /// At launch: on macOS 26 starts the same model download the first recording would, so that recording does not wait or fail.
    /// On macOS 14 and 15 only checks that on-device recognition exists for the language. Once per locale. Log lines only.
    static func prewarm(locale wanted: Locale = wantedLocale, gate: PrewarmGate = prewarmGate,
                        log: (String) -> Void = { NSLog("pointroo: \($0)") }) async {
        guard gate.claim(wanted.identifier) else { return }
        gate.set(.checking)
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            await prewarmWithAnalyzer(locale: wanted, gate: gate, log: log)
            return
        }
        #endif
        guard let recognizer = SFSpeechRecognizer(locale: wanted), recognizer.supportsOnDeviceRecognition else {
            log("speech: no on-device recognition for \(wanted.identifier)")
            gate.set(.failed)
            return
        }
        log("speech: on-device recognition is available for \(wanted.identifier)")
        gate.set(.ready)
    }

    #if compiler(>=6.2)
    @available(macOS 26, *)
    private static func prewarmWithAnalyzer(locale wanted: Locale, gate: PrewarmGate, log: (String) -> Void) async {
        guard let locale = await SpeechTranscriber.supportedLocale(equivalentTo: wanted) else {
            log("speech model: no on-device model for \(wanted.identifier)")
            gate.set(.failed)
            return
        }
        let transcriber = SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [],
                                            attributeOptions: [.audioTimeRange])
        do {
            if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
                log("speech model: downloading for \(locale.identifier)")
                gate.set(.downloading)
                try await request.downloadAndInstall()
                log("speech model: ready for \(locale.identifier)")
            } else {
                log("speech model: already installed for \(locale.identifier)")
            }
            gate.set(.ready)
        } catch {
            log("speech model: \(error)")
            gate.set(.failed)
        }
    }
    #endif

    /// The Retry button: lets the language be claimed again and starts the download again.
    static func retryPrewarm(locale wanted: Locale = wantedLocale, gate: PrewarmGate = prewarmGate) {
        gate.release(wanted.identifier)
        Task.detached(priority: .utility) { await prewarm(locale: wanted, gate: gate) }
    }

    static func words(from audio: URL, locale wanted: Locale = wantedLocale, hints: [String] = projectHints()) async throws -> [Word] {
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            return try await wordsWithAnalyzer(from: audio, locale: wanted, hints: hints)
        }
        #endif
        return try await wordsWithRecognizer(from: audio, locale: wanted, hints: hints)
    }

    #if compiler(>=6.2)
    @available(macOS 26, *)
    private static func wordsWithAnalyzer(from audio: URL, locale wanted: Locale, hints: [String]) async throws -> [Word] {
        guard let locale = await SpeechTranscriber.supportedLocale(equivalentTo: wanted) else {
            throw Failure.noLocale(wanted.identifier)
        }
        let transcriber = SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [],
                                            attributeOptions: [.audioTimeRange])
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            try await request.downloadAndInstall()
        }
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        if !hints.isEmpty {
            let context = AnalysisContext()
            context.contextualStrings[.general] = hints
            try? await analyzer.setContext(context)
        }
        let file = try AVAudioFile(forReading: audio)

        let collect = Task { () throws -> [Word] in
            var out: [Word] = []
            for try await result in transcriber.results {
                for run in result.text.runs {
                    let text = String(result.text[run.range].characters).trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !text.isEmpty, let range = run.audioTimeRange else { continue }
                    out.append(Word(text: text, start: round3(range.start.seconds), end: round3(range.end.seconds)))
                }
            }
            return out
        }
        if let last = try await analyzer.analyzeSequence(from: file) {
            try await analyzer.finalizeAndFinish(through: last)
        } else {
            await analyzer.cancelAndFinishNow()
        }
        return try await collect.value
    }
    #endif

    /// Resumes a continuation once, whatever the callback does afterwards.
    private final class OnceResumer: @unchecked Sendable {
        private let lock = NSLock()
        private var finished = false
        private let continuation: CheckedContinuation<[Word], Error>

        init(_ continuation: CheckedContinuation<[Word], Error>) { self.continuation = continuation }

        func finish(_ result: Result<[Word], Error>) {
            lock.lock()
            let first = !finished
            finished = true
            lock.unlock()
            if first { continuation.resume(with: result) }
        }
    }

    /// macOS 14 and 15: the older engine, on this Mac only (recordings never leave it).
    private static func wordsWithRecognizer(from audio: URL, locale wanted: Locale, hints: [String]) async throws -> [Word] {
        guard let recognizer = SFSpeechRecognizer(locale: wanted), recognizer.supportsOnDeviceRecognition else {
            throw Failure.noLocale(wanted.identifier)
        }
        let status = await withCheckedContinuation { (continuation: CheckedContinuation<SFSpeechRecognizerAuthorizationStatus, Never>) in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
        guard status == .authorized else { throw Failure.notAuthorized }

        let request = SFSpeechURLRecognitionRequest(url: audio)
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        request.contextualStrings = hints

        var task: SFSpeechRecognitionTask?
        let collector = LockedCollector()
        let words = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[Word], Error>) in
            let resumer = OnceResumer(continuation)
            task = recognizer.recognitionTask(with: request) { result, error in
                if let result {
                    let segments = result.bestTranscription.segments.map {
                        RecognizedSegment(text: $0.substring, start: $0.timestamp, duration: $0.duration)
                    }
                    let kept = collector.add(segments, utteranceEnded: result.speechRecognitionMetadata != nil, isFinal: result.isFinal)
                    if let kept {
                        NSLog("pointroo: speech part \(kept.number): \(kept.words) words from \(kept.start)s")
                    }
                    if result.isFinal {
                        resumer.finish(.success(Self.words(fromSegments: collector.segments)))
                        return
                    }
                }
                if let error {
                    let parts = collector.partCount
                    let collected = collector.segments
                    if collected.isEmpty {
                        resumer.finish(.failure(error))
                    } else {
                        NSLog("pointroo: speech ended with error after \(parts) parts: \(error)")
                        resumer.finish(.success(Self.words(fromSegments: collected)))
                    }
                }
            }
        }
        withExtendedLifetime((task, recognizer)) {}
        return words
    }
}

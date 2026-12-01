import XCTest
@testable import PointAndYap

final class TranscriberUtteranceCollectorTests: XCTestCase {
    private func group(_ texts: [String], startingAt start: TimeInterval) -> [Transcriber.RecognizedSegment] {
        texts.enumerated().map { index, text in
            Transcriber.RecognizedSegment(text: text, start: start + Double(index), duration: 0.5)
        }
    }

    private func texts(_ collector: Transcriber.UtteranceCollector) -> [String] {
        collector.segments.map(\.text)
    }

    func testThreeUtterancesWithPausesAreAllKeptInOrder() {
        var collector = Transcriber.UtteranceCollector()
        collector.add(group(["one", "two"], startingAt: 0), utteranceEnded: true, isFinal: false)
        collector.add(group(["three"], startingAt: 10), utteranceEnded: true, isFinal: false)
        collector.add(group(["four", "five"], startingAt: 20), utteranceEnded: false, isFinal: true)
        XCTAssertEqual(texts(collector), ["one", "two", "three", "four", "five"])
        XCTAssertEqual(collector.partCount, 3)
    }

    func testFinalRepeatingLastEndedUtteranceIsNotDoubled() {
        var collector = Transcriber.UtteranceCollector()
        collector.add(group(["one", "two"], startingAt: 0), utteranceEnded: true, isFinal: false)
        collector.add(group(["three", "four"], startingAt: 10), utteranceEnded: true, isFinal: false)
        collector.add(group(["three", "four"], startingAt: 10), utteranceEnded: false, isFinal: true)
        XCTAssertEqual(texts(collector), ["one", "two", "three", "four"])
        XCTAssertEqual(collector.partCount, 2)
    }

    func testCumulativeFinalReplacesWhatWasCollected() {
        var collector = Transcriber.UtteranceCollector()
        collector.add(group(["one", "two"], startingAt: 0), utteranceEnded: true, isFinal: false)
        collector.add(group(["one", "two", "three", "four"], startingAt: 0), utteranceEnded: false, isFinal: true)
        XCTAssertEqual(texts(collector), ["one", "two", "three", "four"])
        XCTAssertEqual(collector.partCount, 1)
    }

    func testCumulativeCheckUsesWordBoundaries() {
        var collector = Transcriber.UtteranceCollector()
        collector.add(group(["I"], startingAt: 0), utteranceEnded: true, isFinal: false)
        collector.add(group(["It", "is"], startingAt: 10), utteranceEnded: false, isFinal: true)
        XCTAssertEqual(texts(collector), ["I", "It", "is"])
        XCTAssertEqual(collector.partCount, 2)
    }

    func testShrinkingPartialKeepsEarlierPartWithoutMetadata() {
        var collector = Transcriber.UtteranceCollector()
        collector.add(group(["one"], startingAt: 0), utteranceEnded: false, isFinal: false)
        collector.add(group(["one", "two"], startingAt: 0), utteranceEnded: false, isFinal: false)
        collector.add(group(["one", "two", "three"], startingAt: 0), utteranceEnded: false, isFinal: false)
        collector.add(group(["one", "two", "three", "four"], startingAt: 0), utteranceEnded: false, isFinal: false)
        let kept = collector.add(group(["five"], startingAt: 0), utteranceEnded: false, isFinal: false)
        XCTAssertTrue(kept)
        collector.add(group(["five", "six"], startingAt: 0), utteranceEnded: false, isFinal: true)
        XCTAssertEqual(texts(collector), ["one", "two", "three", "four", "five", "six"])
        XCTAssertEqual(collector.partCount, 2)
    }

    func testRevisionKeepingWordCountDoesNotCommit() {
        var collector = Transcriber.UtteranceCollector()
        collector.add(group(["to", "go"], startingAt: 0), utteranceEnded: false, isFinal: false)
        let kept = collector.add(group(["two", "go"], startingAt: 0), utteranceEnded: false, isFinal: false)
        XCTAssertFalse(kept)
        XCTAssertEqual(collector.partCount, 0)
        XCTAssertEqual(texts(collector), ["two", "go"])
    }

    func testPartialsOnlyReplaceTheCurrentGroup() {
        var collector = Transcriber.UtteranceCollector()
        collector.add(group(["one"], startingAt: 0), utteranceEnded: false, isFinal: false)
        collector.add(group(["one", "two"], startingAt: 0), utteranceEnded: false, isFinal: false)
        collector.add(group(["one", "two", "three"], startingAt: 0), utteranceEnded: false, isFinal: false)
        XCTAssertEqual(collector.partCount, 0)
        XCTAssertEqual(texts(collector), ["one", "two", "three"])
    }

    func testWithoutAFinalResultCommittedPlusCurrentIsReturned() {
        var collector = Transcriber.UtteranceCollector()
        collector.add(group(["one", "two"], startingAt: 0), utteranceEnded: true, isFinal: false)
        collector.add(group(["three"], startingAt: 10), utteranceEnded: false, isFinal: false)
        collector.add(group(["three", "four"], startingAt: 10), utteranceEnded: false, isFinal: false)
        XCTAssertEqual(texts(collector), ["one", "two", "three", "four"])
    }

    func testTimestampResetIsShiftedForward() {
        var collector = Transcriber.UtteranceCollector()
        collector.add(group(["one", "two"], startingAt: 0), utteranceEnded: true, isFinal: false)
        collector.add(group(["three", "four"], startingAt: 0), utteranceEnded: false, isFinal: true)
        let segments = collector.segments
        XCTAssertEqual(segments.map(\.text), ["one", "two", "three", "four"])
        XCTAssertEqual(segments[1].start + segments[1].duration, 1.5, accuracy: 0.0001)
        XCTAssertEqual(segments[2].start, 1.5, accuracy: 0.0001)
        XCTAssertEqual(segments[3].start, 2.5, accuracy: 0.0001)
        XCTAssertEqual(segments.map(\.start), segments.map(\.start).sorted())
    }

    func testEmptyGroupsAreIgnored() {
        var collector = Transcriber.UtteranceCollector()
        collector.add([], utteranceEnded: true, isFinal: false)
        collector.add(group(["one"], startingAt: 0), utteranceEnded: true, isFinal: false)
        collector.add([], utteranceEnded: false, isFinal: true)
        XCTAssertEqual(texts(collector), ["one"])
        XCTAssertEqual(collector.partCount, 1)
    }

    func testWordsFromCollectorOutputGiveTheJoinedWords() {
        var collector = Transcriber.UtteranceCollector()
        collector.add(group(["hello", "there"], startingAt: 0), utteranceEnded: true, isFinal: false)
        collector.add(group(["my", "friend"], startingAt: 5), utteranceEnded: false, isFinal: true)
        let words = Transcriber.words(fromSegments: collector.segments)
        XCTAssertEqual(words.map(\.text), ["hello", "there", "my", "friend"])
        XCTAssertEqual(words.map(\.start), [0, 1, 5, 6])
        XCTAssertEqual(words.map(\.end), [0.5, 1.5, 5.5, 6.5])
    }
}

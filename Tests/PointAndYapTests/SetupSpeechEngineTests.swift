import XCTest
@testable import PointAndYap

/// The Setup checklist on macOS 14 and 15 (older speech engine) and on macOS 26.
final class SetupSpeechEngineTests: XCTestCase {
    private func inputs(older: Bool, speech: SpeechState = .ready, speechRecognition: Bool = false, denied: Set<String> = []) -> SetupInputs {
        SetupInputs(inApplications: true, microphone: true, screenRecording: true, accessibility: true, denied: denied,
                    claudeFound: true, toolAdded: true, stopHookAdded: true, speech: speech,
                    olderSpeechEngine: older, speechRecognition: speechRecognition)
    }

    private func row(_ id: String, in rows: [[String: Any]]) -> [String: Any]? {
        rows.first { ($0["id"] as? String) == id }
    }

    private func ids(_ rows: [[String: Any]]) -> [String] {
        rows.compactMap { $0["id"] as? String }
    }

    func testSpeechRecognitionRowIsOnlyOnTheOlderEngine() {
        XCTAssertNil(row("speechRecognition", in: SetupStatus.rows(inputs(older: false))))
        XCTAssertNotNil(row("speechRecognition", in: SetupStatus.rows(inputs(older: true))))
    }

    func testSpeechRecognitionRowSitsRightAfterAccessibility() {
        let order = ids(SetupStatus.rows(inputs(older: true)))
        let accessibilityIndex = order.firstIndex(of: "accessibility")
        XCTAssertNotNil(accessibilityIndex)
        XCTAssertEqual(order[(accessibilityIndex ?? 0) + 1], "speechRecognition")
    }

    func testRowsOnMacOS26AreUnchanged() {
        XCTAssertEqual(ids(SetupStatus.rows(inputs(older: false))),
                       ["applications", "microphone", "screenRecording", "accessibility", "claudeCode", "tool", "stopHook", "speech"])
    }

    func testSpeechRecognitionDone() {
        let found = row("speechRecognition", in: SetupStatus.rows(inputs(older: true, speechRecognition: true)))
        XCTAssertEqual(found?["state"] as? String, "done")
        XCTAssertNil(found?["action"])
    }

    func testSpeechRecognitionTodo() {
        let found = row("speechRecognition", in: SetupStatus.rows(inputs(older: true)))
        XCTAssertEqual(found?["state"] as? String, "todo")
        XCTAssertEqual(found?["action"] as? String, "allowSpeechRecognition")
        XCTAssertNil(found?["detail"])
    }

    func testSpeechRecognitionDeniedAfterAsking() {
        let found = row("speechRecognition", in: SetupStatus.rows(inputs(older: true, denied: ["speechRecognition"])))
        XCTAssertEqual(found?["state"] as? String, "todo")
        XCTAssertEqual(found?["detail"] as? String, "denied")
        XCTAssertEqual(found?["action"] as? String, "openSpeechRecognitionSettings")
    }

    func testSpeechRecognitionAllowedIsNotDeniedEvenIfAskedBefore() {
        let found = row("speechRecognition", in: SetupStatus.rows(inputs(older: true, speechRecognition: true, denied: ["speechRecognition"])))
        XCTAssertEqual(found?["state"] as? String, "done")
    }

    func testSpeechRowBusyOnTheOlderEngineSaysOlder() {
        for state in [SpeechState.checking, .downloading] {
            let found = row("speech", in: SetupStatus.rows(inputs(older: true, speech: state)))
            XCTAssertEqual(found?["state"] as? String, "busy")
            XCTAssertEqual(found?["detail"] as? String, "older")
        }
    }

    func testSpeechRowBusyOnMacOS26HasNoDetail() {
        let found = row("speech", in: SetupStatus.rows(inputs(older: false, speech: .downloading)))
        XCTAssertEqual(found?["state"] as? String, "busy")
        XCTAssertNil(found?["detail"])
    }

    func testSpeechRowFailedOnTheOlderEngineIsUnavailable() {
        let found = row("speech", in: SetupStatus.rows(inputs(older: true, speech: .failed)))
        XCTAssertEqual(found?["state"] as? String, "todo")
        XCTAssertEqual(found?["detail"] as? String, "unavailable")
        XCTAssertEqual(found?["action"] as? String, "retrySpeech")
    }

    func testSpeechRowFailedOnMacOS26IsFailed() {
        let found = row("speech", in: SetupStatus.rows(inputs(older: false, speech: .failed)))
        XCTAssertEqual(found?["detail"] as? String, "failed")
        XCTAssertEqual(found?["action"] as? String, "retrySpeech")
    }

    func testSpeechRowReadyHasNoDetail() {
        let found = row("speech", in: SetupStatus.rows(inputs(older: true, speech: .ready)))
        XCTAssertEqual(found?["state"] as? String, "done")
        XCTAssertNil(found?["detail"])
    }

    func testEveryRowActionIsAnAcceptedId() {
        let rows = SetupStatus.rows(inputs(older: true, speech: .failed, denied: ["speechRecognition"]))
        for entry in rows {
            if let action = entry["action"] as? String { XCTAssertTrue(SetupStatus.actions.contains(action), action) }
        }
    }

    func testNewActionIdsAreAccepted() {
        XCTAssertTrue(SetupStatus.actions.contains("allowSpeechRecognition"))
        XCTAssertTrue(SetupStatus.actions.contains("openSpeechRecognitionSettings"))
    }

    func testSpeechRecognitionSettingsPane() {
        XCTAssertEqual(SetupStatus.settingsPane("speechRecognition"),
                       "x-apple.systempreferences:com.apple.preference.security?Privacy_SpeechRecognition")
    }

    func testHintWordsFollowTheEngine() {
        XCTAssertEqual(Hint.speechFailure(olderEngine: false).message, "Speech download failed.")
        XCTAssertEqual(Hint.speechFailure(olderEngine: true).message, "Speech is not set up for your language.")
        for older in [false, true] {
            let hint = Hint.speechFailure(olderEngine: older)
            XCTAssertEqual(hint.actionLabel, "Retry")
            XCTAssertEqual(hint.action, "retrySpeech")
            XCTAssertEqual(hint.tone, "warn")
        }
        XCTAssertEqual(Hint.speechFailed.message, "Speech download failed.")
    }
}

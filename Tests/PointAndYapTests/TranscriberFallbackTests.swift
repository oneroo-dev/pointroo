import XCTest
@testable import PointAndYap

final class TranscriberFallbackTests: XCTestCase {
    func testSegmentsBecomeWordsWithEndAsStartPlusDuration() {
        let words = Transcriber.words(fromSegments: [
            .init(text: "hello", start: 0.5, duration: 0.25),
            .init(text: "world", start: 1.0, duration: 0.5),
        ])
        XCTAssertEqual(words.map(\.text), ["hello", "world"])
        XCTAssertEqual(words.map(\.start), [0.5, 1.0])
        XCTAssertEqual(words.map(\.end), [0.75, 1.5])
    }

    func testTextIsTrimmed() {
        let words = Transcriber.words(fromSegments: [.init(text: "  fix \n", start: 0, duration: 1)])
        XCTAssertEqual(words.map(\.text), ["fix"])
    }

    func testEmptyAndBlankSegmentsAreSkipped() {
        let words = Transcriber.words(fromSegments: [
            .init(text: "", start: 0, duration: 1),
            .init(text: "   ", start: 1, duration: 1),
            .init(text: "this", start: 2, duration: 1),
        ])
        XCTAssertEqual(words.map(\.text), ["this"])
    }

    func testTimesAreRoundedToThreeDecimals() {
        let words = Transcriber.words(fromSegments: [.init(text: "one", start: 1.23456, duration: 0.11111)])
        XCTAssertEqual(words.first?.start ?? -1, 1.235, accuracy: 0.0000001)
        XCTAssertEqual(words.first?.end ?? -1, 1.346, accuracy: 0.0000001)
    }

    func testOrderIsKept() {
        let words = Transcriber.words(fromSegments: [
            .init(text: "c", start: 3, duration: 1),
            .init(text: "a", start: 1, duration: 1),
            .init(text: "b", start: 2, duration: 1),
        ])
        XCTAssertEqual(words.map(\.text), ["c", "a", "b"])
    }

    func testNoSegmentsGiveNoWords() {
        XCTAssertTrue(Transcriber.words(fromSegments: []).isEmpty)
    }
}

import XCTest
@testable import PointAndYap

final class WindowChoiceTests: XCTestCase {
    private func point(app: String = "Dia", bundleID: String? = "com.dia", window: String? = "Beeproo", x: Double = 500, y: Double = 400) -> PointEvent {
        PointEvent(index: 0, t: 0, end: 1, at: Pt(x: x, y: y), kind: "dwell", app: app, bundleID: bundleID,
                   window: window, url: nil, element: nil, frame: nil)
    }

    private func window(_ id: UInt32, bundle: String = "com.dia", title: String = "Beeproo", frame: CGRect = CGRect(x: 0, y: 0, width: 1000, height: 800)) -> WindowChoice.Candidate {
        WindowChoice.Candidate(id: id, app: "Dia", bundleID: bundle, title: title, frame: frame)
    }

    func testAnotherAppIsNeverPicked() {
        XCTAssertNil(WindowChoice.pick(from: [window(1, bundle: "com.other", title: "Beeproo")], for: point()))
    }

    func testSameTitleWins() {
        XCTAssertEqual(WindowChoice.pick(from: [window(1, title: "Other"), window(2, title: "Beeproo")], for: point()), 2)
    }

    func testOnlyWindowOfTheAppIsUsedWhenTheTitleChanged() {
        XCTAssertEqual(WindowChoice.pick(from: [window(1, title: "Renamed tab"), window(3, bundle: "com.other")], for: point()), 1)
    }

    func testSeveralWindowsWithoutTitleMatchUseTheOneUnderTheSpot() {
        let left = window(1, title: "A", frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        let right = window(2, title: "B", frame: CGRect(x: 400, y: 0, width: 800, height: 800))
        XCTAssertEqual(WindowChoice.pick(from: [left, right], for: point(window: "C")), 2)
        XCTAssertNil(WindowChoice.pick(from: [left, right], for: point(window: "C", x: 5000)))
    }
}

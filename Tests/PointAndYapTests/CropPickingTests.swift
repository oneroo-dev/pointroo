import XCTest
@testable import PointAndYap

/// Which rests get a picture, which share one, and the box each picture shows. The recording used here is a copy of the points of
/// one real session (values typed in below, nothing is read from the user's folders).
final class CropPickingTests: XCTestCase {
    private let display = CGRect(x: 0, y: 0, width: 3840, height: 2160)

    private func point(_ index: Int, start: Double, rest: Double, x: Double, y: Double, kind: String = "dwell",
                       role: String = "AXTextArea", value: String? = "~ ", title: String? = nil,
                       frame: CGRect? = nil, path: [String] = ["AXApplication 'Shellroo'", "AXWindow 'Shellroo · ~'"]) -> PointEvent {
        PointEvent(index: index, t: start, end: start + rest, at: Pt(x: x, y: y), kind: kind, app: "warp-oss", bundleID: nil,
                   window: nil, url: nil,
                   element: Element(role: role, title: title, value: value, frame: frame.map { Rect($0) }, path: path), frame: nil)
    }

    private func candidate(_ point: PointEvent, sentence: Int) -> CropPicking.Candidate {
        CropPicking.Candidate(point: point, sentence: sentence)
    }

    /// The 11 points of the recording, with the sentence each was spoken in (from its session.md).
    private func recording() -> [CropPicking.Candidate] {
        let dia = ["AXApplication 'Dia'", "AXWindow 'Work: Resolve'", "AXScrollArea"]
        let webFrame = CGRect(x: 285, y: 877, width: 1501, height: 1277)
        let cardFrame = CGRect(x: 1280, y: 363, width: 1280, height: 800)
        let tinkerooFrame = CGRect(x: 1778, y: 65, width: 1175, height: 843)
        let tinkeroo = ["AXApplication 'Electron'", "AXWindow 'Tinkeroo · h2-project'", "AXGroup 'Tinkeroo · h2-project'", "AXGroup"]
        return [
            candidate(point(0, start: 0, rest: 0.817, x: 1570.8, y: 1320.7, role: "AXWebArea", value: nil,
                            title: "Resolve MR (!21449) GitLab", frame: webFrame, path: dia), sentence: 0),
            candidate(point(1, start: 2.784, rest: 0.51, x: 1314.8, y: 860.4, frame: cardFrame), sentence: 0),
            candidate(point(2, start: 6.017, rest: 1.333, x: 1487.2, y: 973.1, frame: cardFrame), sentence: 3),
            candidate(point(3, start: 7.35, rest: 3.167, x: 1501.4, y: 967.8, frame: cardFrame), sentence: 3),
            candidate(point(4, start: 10.517, rest: 3.467, x: 1496.3, y: 974.4, frame: cardFrame), sentence: 3),
            candidate(point(5, start: 13.984, rest: 0.666, x: 1488, y: 976.6, frame: cardFrame), sentence: 3),
            candidate(point(6, start: 14.65, rest: 0.4, x: 1480.6, y: 983.9, frame: cardFrame), sentence: 3),
            candidate(point(7, start: 16.317, rest: 0.733, x: 1337.2, y: 955.9, frame: cardFrame), sentence: 4),
            candidate(point(8, start: 18.55, rest: 1.3, x: 1436.6, y: 960.9, frame: cardFrame), sentence: 4),
            candidate(point(9, start: 19.917, rest: 0.4, x: 1424.5, y: 939.5, frame: cardFrame), sentence: 5),
            candidate(point(10, start: 22.75, rest: 1.208, x: 1872.4, y: 204.7, role: "AXScrollArea", value: nil,
                            frame: tinkerooFrame, path: tinkeroo), sentence: 6),
        ]
    }

    func testRecordingKeepsTheFirstPointOfEachSentenceAndEachNewElement() {
        let kept = CropPicking.pick(recording()).map { $0.point.index + 1 }
        XCTAssertEqual(kept, [1, 2, 3, 8, 11])
    }

    func testRecordingRunsAreDiaAloneTheCardRestsAndTinkerooAlone() {
        let runs = CropPicking.runs(of: recording().map(\.point))
        XCTAssertEqual(runs.map { $0.map { $0.index + 1 } }, [[1], [2, 3, 4, 5, 6, 7, 8, 9, 10], [11]])
        XCTAssertEqual(CropPicking.appName(for: runs[0][0]), "Dia")
        XCTAssertEqual(CropPicking.appName(for: runs[1][0]), "Shellroo")
    }

    func testRecordingPicturesAreOneEachForDiaAndTinkerooAndOneGroupListingTheKeptRests() {
        let candidates = recording()
        let shown = CropPicking.shown(kept: CropPicking.pick(candidates), runs: CropPicking.runs(of: candidates.map(\.point)))
        XCTAssertEqual(shown.map { $0.run.count }, [1, 9, 1])
        XCTAssertEqual(shown[1].kept.map { $0.index + 1 }, [2, 3, 8])
        XCTAssertEqual(shown[1].run[0].index, 1, "the picture is named after the first rest of the run")
    }

    func testRecordingGroupBoxHoldsEveryRestOfTheCardRuns() {
        let run = CropPicking.runs(of: recording().map(\.point))[1]
        let box = CropPicking.cropBox(for: run, display: display)
        XCTAssertEqual(box.width, 900)
        XCTAssertEqual(box.height, 600)
        XCTAssertEqual(box.minX, 958.1, accuracy: 0.01)
        XCTAssertEqual(box.minY, 622.15, accuracy: 0.01)
        for rest in run { XCTAssertTrue(box.contains(CGPoint(x: rest.at.x, y: rest.at.y))) }
        XCTAssertTrue(box.contains(CGPoint(x: 1314.8, y: 860.4)))
        XCTAssertTrue(box.contains(CGPoint(x: 1501.4, y: 983.9)))
    }

    func testSameElementMovedFarIsKept() {
        let first = candidate(point(0, start: 0, rest: 1, x: 1000, y: 1000), sentence: 0)
        let far = candidate(point(1, start: 2, rest: 1, x: 1150, y: 1000), sentence: 0)
        let near = candidate(point(2, start: 4, rest: 1, x: 1149, y: 1000), sentence: 0)
        XCTAssertEqual(CropPicking.pick([first, far]).map { $0.point.index }, [0, 1])
        XCTAssertEqual(CropPicking.pick([first, near]).map { $0.point.index }, [0])
    }

    func testSameElementSameSpotInAnotherSentenceIsKept() {
        let first = candidate(point(0, start: 0, rest: 1, x: 1000, y: 1000), sentence: 0)
        let later = candidate(point(1, start: 5, rest: 1, x: 1010, y: 1000), sentence: 1)
        XCTAssertEqual(CropPicking.pick([first, later]).map { $0.point.index }, [0, 1])
    }

    func testDifferentElementIsKeptEvenWhenClose() {
        let first = candidate(point(0, start: 0, rest: 1, x: 1000, y: 1000), sentence: 0)
        let other = candidate(point(1, start: 2, rest: 1, x: 1005, y: 1000, role: "AXButton", value: nil, title: "Save"), sentence: 0)
        XCTAssertEqual(CropPicking.pick([first, other]).map { $0.point.index }, [0, 1])
    }

    func testShortRestIsDroppedButAClickIsAlwaysKept() {
        let first = candidate(point(0, start: 0, rest: 1, x: 1000, y: 1000), sentence: 0)
        let travel = candidate(point(1, start: 2, rest: 0.49, x: 2000, y: 1000), sentence: 0)
        let click = candidate(point(2, start: 3, rest: 0.05, x: 1001, y: 1000, kind: "click"), sentence: 0)
        let secondClick = candidate(point(3, start: 4, rest: 0.05, x: 1001, y: 1000, kind: "click"), sentence: 0)
        XCTAssertEqual(CropPicking.pick([first, travel, click, secondClick]).map { $0.point.index }, [0, 2, 3])
    }

    func testShortRestsAndOtherSentencesStayInTheRun() {
        let first = point(0, start: 0, rest: 1, x: 1000, y: 1000)
        let shortRest = point(1, start: 2, rest: 0.2, x: 1200, y: 1050)
        let laterSentence = point(2, start: 4, rest: 1, x: 1350, y: 1100)
        XCTAssertEqual(CropPicking.runs(of: [first, shortRest, laterSentence]).map { $0.map(\.index) }, [[0, 1, 2]])
    }

    func testRunsSplitOnDistanceFromTheFirstRestElementPauseAndClick() {
        let first = point(0, start: 0, rest: 1, x: 1000, y: 1000)
        let tooFar = point(1, start: 2, rest: 1, x: 1451, y: 1000)
        let afterFar = point(2, start: 4, rest: 1, x: 1460, y: 1000)
        let otherElement = point(3, start: 6, rest: 1, x: 1400, y: 1000, role: "AXButton", value: nil, title: "Save")
        let click = point(4, start: 8, rest: 0.05, x: 1400, y: 1000, kind: "click", role: "AXButton", value: nil, title: "Save")
        let afterClick = point(5, start: 9, rest: 1, x: 1400, y: 1000, role: "AXButton", value: nil, title: "Save")
        let runs = CropPicking.runs(of: [first, tooFar, afterFar, otherElement, click, afterClick])
        XCTAssertEqual(runs.map { $0.map(\.index) }, [[0], [1, 2], [3], [4], [5]])
        let paused = point(6, start: 16.01, rest: 1, x: 1005, y: 1000)
        let resumed = point(7, start: 22, rest: 1, x: 1005, y: 1000)
        XCTAssertEqual(CropPicking.runs(of: [first, paused, resumed]).map { $0.map(\.index) }, [[0], [6, 7]])
    }

    func testRunKeepsRestsWithinFiveSecondsAndDistanceMeasuredFromTheFirstRest() {
        let first = point(0, start: 0, rest: 1, x: 1000, y: 1000)
        let second = point(1, start: 6, rest: 1, x: 1400, y: 1000)
        let third = point(2, start: 8, rest: 1, x: 1440, y: 1000)
        XCTAssertEqual(CropPicking.runs(of: [first, second, third]).map { $0.map(\.index) }, [[0, 1, 2]])
        let pausedSecond = point(1, start: 6.5, rest: 1, x: 1400, y: 1000)
        XCTAssertEqual(CropPicking.runs(of: [first, pausedSecond]).map { $0.map(\.index) }, [[0], [1]])
    }

    func testGroupBoxHasTheNormalSizeForCloseRests() {
        let box = CropPicking.groupRect(positions: [CGPoint(x: 1000, y: 1000), CGPoint(x: 1700, y: 1100)], display: display)
        XCTAssertEqual(box, CGRect(x: 900, y: 750, width: 900, height: 600))
    }

    func testGroupBoxGrowsToFitTheSpreadAndKeepsAMargin() {
        let box = CropPicking.groupRect(positions: [CGPoint(x: 500, y: 500), CGPoint(x: 1400, y: 700)], display: display)
        XCTAssertEqual(box, CGRect(x: 420, y: 300, width: 1060, height: 600))
        XCTAssertTrue(box.contains(CGPoint(x: 420 + 80, y: 500)))
    }

    func testGroupBoxStaysInsideTheDisplayAndNeverExceedsIt() {
        let corner = CropPicking.groupRect(positions: [CGPoint(x: 10, y: 10), CGPoint(x: 100, y: 50)], display: display)
        XCTAssertEqual(corner, CGRect(x: 0, y: 0, width: 900, height: 600))
        let small = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let wide = CropPicking.groupRect(positions: [CGPoint(x: 0, y: 0), CGPoint(x: 3000, y: 0)], display: small)
        XCTAssertEqual(wide.width, 1920)
        XCTAssertEqual(wide.minX, 0)
    }

    func testSmallElementIsCentredWhole() {
        let frame = CGRect(x: 1000, y: 500, width: 300, height: 200)
        let box = CropPicking.framedRect(point: CGPoint(x: 1050, y: 550), elementFrame: frame, display: display)
        XCTAssertEqual(box, CGRect(x: 700, y: 300, width: 900, height: 600))
        XCTAssertTrue(box.contains(frame))
    }

    func testLargeOrMissingOrFarElementFrameCentresOnTheCursor() {
        let cursor = CGPoint(x: 1050, y: 550)
        let expected = Builder.cropRect(center: cursor, display: display)
        XCTAssertEqual(CropPicking.framedRect(point: cursor, elementFrame: CGRect(x: 0, y: 0, width: 1280, height: 400), display: display), expected)
        XCTAssertEqual(CropPicking.framedRect(point: cursor, elementFrame: CGRect(x: 0, y: 0, width: 400, height: 700), display: display), expected)
        XCTAssertEqual(CropPicking.framedRect(point: cursor, elementFrame: nil, display: display), expected)
        XCTAssertEqual(CropPicking.framedRect(point: cursor, elementFrame: CGRect(x: 2000, y: 2000, width: 100, height: 100), display: display), expected)
    }

    func testCropBoxUsesTheGroupBoxForARunAndElementFramingForOnePoint() {
        let frame = CGRect(x: 1000, y: 500, width: 300, height: 200)
        let lone = point(0, start: 0, rest: 1, x: 1050, y: 550, frame: frame)
        XCTAssertEqual(CropPicking.cropBox(for: [lone], display: display), CGRect(x: 700, y: 300, width: 900, height: 600))
        let other = point(1, start: 2, rest: 1, x: 1250, y: 650, frame: frame)
        XCTAssertEqual(CropPicking.cropBox(for: [lone, other], display: display),
                       CropPicking.groupRect(positions: [CGPoint(x: 1050, y: 550), CGPoint(x: 1250, y: 650)], display: display))
    }

    func testAppNameComesFromTheElementPathThenTheFrontmostApp() {
        let overDia = point(0, start: 0, rest: 1, x: 1, y: 1, path: ["AXApplication 'Dia'", "AXWindow 'Work'"])
        XCTAssertEqual(CropPicking.appName(for: overDia), "Dia")
        let noPath = point(1, start: 0, rest: 1, x: 1, y: 1, path: [])
        XCTAssertEqual(CropPicking.appName(for: noPath), "warp-oss")
        let windowFirst = point(2, start: 0, rest: 1, x: 1, y: 1, path: ["AXWindow 'Settings'"])
        XCTAssertEqual(CropPicking.appName(for: windowFirst), "warp-oss")
        XCTAssertEqual(CropPicking.applicationName(fromPathEntry: "AXApplication 'Bob's App'"), "Bob's App")
        XCTAssertNil(CropPicking.applicationName(fromPathEntry: "AXApplication ''"))
    }

    func testPointLineNamesTheAppUnderTheCursor() {
        var crops: [URL] = []
        let overDia = point(0, start: 0, rest: 1, x: 1, y: 1, path: ["AXApplication 'Dia'"])
        let line = Items.pointLine(overDia, URL(fileURLWithPath: "/nonexistent-pointroo-test"), &crops)
        XCTAssertTrue(line.contains("dwell in Dia"), line)
        XCTAssertFalse(line.contains("warp-oss"), line)
    }

    func testGroupLineListsEveryMarkerNumberOnce() {
        var crops: [URL] = []
        let group = [point(2, start: 0, rest: 1, x: 100, y: 200), point(3, start: 2, rest: 1, x: 300, y: 250), point(4, start: 4, rest: 1, x: 500, y: 300)]
        let line = Items.groupLine(group, kept: group, URL(fileURLWithPath: "/nonexistent-pointroo-test"), &crops)
        XCTAssertTrue(line.hasPrefix("- [3]-[5] rested around (100, 200) in Shellroo"), line)
        let keptOnly = Items.groupLine(group, kept: [group[0], group[2]], URL(fileURLWithPath: "/nonexistent-pointroo-test"), &crops)
        XCTAssertTrue(keptOnly.hasPrefix("- [3], [5] rested around"), keptOnly)
        XCTAssertTrue(line.contains("(300, 250)"), line)
        XCTAssertEqual(CropPicking.markerText([3, 5, 8]), "[3], [5], [8]")
        XCTAssertEqual(CropPicking.markerText([4]), "[4]")
    }

    func testPicturesNoteIsPlain() {
        XCTAssertEqual(CropPicking.picturesNote,
                       "Pictures: one each time the cursor rests or you click; rests close together are shown in one picture.")
    }
}

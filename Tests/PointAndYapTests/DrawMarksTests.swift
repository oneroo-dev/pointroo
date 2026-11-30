import XCTest
@testable import PointAndYap

/// F3, draw on screen: the shape guess, undo and cancel, the fade, which point a mark belongs to, the crops with marks burned in,
/// the item text and the setting. No windows and no events: the overlay itself is not tested here.
/// Every file is written in a temporary folder that the test removes.
final class DrawMarksTests: XCTestCase {
    override class func setUp() { _ = PointAndYapTests.root }

    private func arc(center: Pt = Pt(x: 300, y: 300), radius: Double = 100, sweep: Double, count: Int = 60) -> [Pt] {
        (0..<count).map { index in
            let angle = sweep * Double(index) / Double(count - 1)
            return Pt(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
        }
    }

    /// A round stroke whose end is `chord` points away from its start.
    private func circle(chord: Double, radius: Double = 100) -> [Pt] {
        arc(radius: radius, sweep: 2 * Double.pi - 2 * asin(chord / (2 * radius)))
    }

    private func line(from start: Pt, to end: Pt, count: Int) -> [Pt] {
        (0..<count).map { index in
            let fraction = Double(index) / Double(count - 1)
            return Pt(x: start.x + (end.x - start.x) * fraction, y: start.y + (end.y - start.y) * fraction)
        }
    }

    private func arrowStroke(flick: [Pt] = [Pt(x: 192, y: 8), Pt(x: 185, y: 15)]) -> [Pt] {
        line(from: Pt(x: 0, y: 0), to: Pt(x: 200, y: 0), count: 12) + flick
    }

    private func temporaryFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("draw-marks-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("frames"), withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return folder
    }

    func testRoundStrokeThatEndsNearItsStartBecomesAnEllipse() {
        guard case .ellipse(let rect) = DrawGeometry.guess(circle(chord: 10)) else { return XCTFail("not an ellipse") }
        XCTAssertEqual(rect.x, 200, accuracy: 3)
        XCTAssertEqual(rect.w, 200, accuracy: 6)
        XCTAssertEqual(rect.h, 200, accuracy: 6)
    }

    func testFlickedStraightStrokeBecomesAnArrowToTheTip() {
        let points = arrowStroke()
        XCTAssertEqual(DrawGeometry.guess(points), .arrow(from: Pt(x: 0, y: 0), to: Pt(x: 200, y: 0)))
    }

    func testWigglyLineStaysFreehand() {
        let points = (0..<40).map { Pt(x: Double($0) * 5, y: sin(Double($0)) * 30) }
        XCTAssertEqual(DrawGeometry.guess(points), .freehand)
    }

    func testStraightLineWithoutAFlickStaysFreehand() {
        XCTAssertEqual(DrawGeometry.guess(line(from: Pt(x: 0, y: 0), to: Pt(x: 200, y: 0), count: 20)), .freehand)
    }

    func testBigFlickIsNotAnArrow() {
        let points = arrowStroke(flick: [Pt(x: 150, y: 50), Pt(x: 120, y: 100)])
        XCTAssertEqual(DrawGeometry.guess(points), .freehand)
    }

    func testClosedLineBackAndForthIsNotAnEllipse() {
        let there = line(from: Pt(x: 0, y: 0), to: Pt(x: 200, y: 0), count: 10)
        XCTAssertEqual(DrawGeometry.guess(there + there.reversed()), .freehand)
    }

    func testEndWithinFortyPointsIsClosedAndJustPastFortyIsNot() {
        XCTAssertTrue(DrawGeometry.isClosed(start: Pt(x: 0, y: 0), end: Pt(x: 40, y: 0)))
        XCTAssertFalse(DrawGeometry.isClosed(start: Pt(x: 0, y: 0), end: Pt(x: 40.01, y: 0)))
        if case .ellipse = DrawGeometry.guess(circle(chord: 39.9)) {} else { XCTFail("39.9 points apart should be an ellipse") }
        XCTAssertEqual(DrawGeometry.guess(circle(chord: 40.5)), .freehand)
    }

    func testTidyOffAlwaysKeepsTheDrawnLine() {
        XCTAssertEqual(DrawGeometry.shape(for: circle(chord: 10), tidy: false), .freehand)
        XCTAssertEqual(DrawGeometry.shape(for: arrowStroke(), tidy: false), .freehand)
        var set = MarkSet()
        let mark = set.add(points: circle(chord: 10), screen: 1, start: 1, end: 2, tidy: false)
        XCTAssertEqual(mark?.shape, .freehand)
        let tidyMark = set.add(points: circle(chord: 10), screen: 1, start: 3, end: 4, tidy: true)
        if case .ellipse = tidyMark?.shape {} else { XCTFail("tidy on should give an ellipse") }
    }

    func testUndoRemovesTheLastMarkAndCancelClearsAll() {
        var set = MarkSet()
        let first = set.add(points: arrowStroke(), screen: 1, start: 1, end: 2, tidy: true)
        let second = set.add(points: circle(chord: 10), screen: 1, start: 3, end: 4, tidy: true)
        XCTAssertEqual(set.marks.map(\.id), [1, 2])
        XCTAssertEqual(set.undo()?.id, second?.id)
        XCTAssertEqual(set.marks.map(\.id), [1])
        XCTAssertEqual(first?.id, 1)
        let third = set.add(points: circle(chord: 10), screen: 1, start: 5, end: 6, tidy: true)
        XCTAssertEqual(third?.id, 3, "ids are not reused after an undo")
        set.clear()
        XCTAssertTrue(set.marks.isEmpty)
        XCTAssertNil(set.undo())
    }

    func testAClickOrATinyDragMakesNoMark() {
        var set = MarkSet()
        XCTAssertNil(set.add(points: [Pt(x: 5, y: 5)], screen: 1, start: 1, end: 1, tidy: true))
        XCTAssertNil(set.add(points: [Pt(x: 5, y: 5), Pt(x: 7, y: 6)], screen: 1, start: 1, end: 1, tidy: true))
        XCTAssertTrue(set.marks.isEmpty)
    }

    func testFadeStartsFourSecondsAfterReleaseAndTakesOneSecond() {
        XCTAssertEqual(DrawFade.opacity(secondsSinceRelease: 0), 1)
        XCTAssertEqual(DrawFade.opacity(secondsSinceRelease: 4), 1)
        XCTAssertEqual(DrawFade.opacity(secondsSinceRelease: 4.5), 0.5, accuracy: 0.0001)
        XCTAssertEqual(DrawFade.opacity(secondsSinceRelease: 5), 0)
        XCTAssertEqual(DrawFade.opacity(secondsSinceRelease: 60), 0)
    }

    func testPluggingAScreenInOrOutKeepsThePanelsOfScreensThatStay() {
        let main = ScreenPlacement(displayID: 1, frame: CGRect(x: 0, y: 0, width: 1600, height: 1000), primaryHeight: 1000)
        let side = ScreenPlacement(displayID: 2, frame: CGRect(x: 1600, y: 0, width: 1200, height: 800), primaryHeight: 1000)
        let none = ScreenPlacement.changes(current: [main, side], wanted: [main, side])
        XCTAssertTrue(none.remove.isEmpty && none.add.isEmpty)
        let unplugged = ScreenPlacement.changes(current: [main, side], wanted: [main])
        XCTAssertEqual(unplugged.remove, [1])
        XCTAssertTrue(unplugged.add.isEmpty)
        let plugged = ScreenPlacement.changes(current: [main], wanted: [main, side])
        XCTAssertTrue(plugged.remove.isEmpty)
        XCTAssertEqual(plugged.add, [1])
        var moved = side
        moved.frame.origin.x = 1700
        let rearranged = ScreenPlacement.changes(current: [main, side], wanted: [main, moved])
        XCTAssertEqual(rearranged.remove, [1])
        XCTAssertEqual(rearranged.add, [1])
    }

    func testOptionZIsUndoOnlyWithOptionAndNoCommandOrControl() {
        XCTAssertTrue(DrawUndoKey.isUndo(keyCode: 6, flags: .maskAlternate))
        XCTAssertFalse(DrawUndoKey.isUndo(keyCode: 6, flags: []))
        XCTAssertFalse(DrawUndoKey.isUndo(keyCode: 7, flags: .maskAlternate))
        XCTAssertFalse(DrawUndoKey.isUndo(keyCode: 6, flags: [.maskAlternate, .maskCommand]))
        XCTAssertFalse(DrawUndoKey.isUndo(keyCode: 6, flags: [.maskAlternate, .maskControl]))
    }

    private func pointEvent(_ index: Int, t: Double, end: Double, at: Pt = Pt(x: 800, y: 500), frame: String? = nil) -> PointEvent {
        PointEvent(index: index, t: t, end: end, at: at, kind: "dwell", app: "Sample", bundleID: nil, window: nil, url: nil,
                   element: nil, frame: frame)
    }

    private func mark(_ id: Int, start: Double, end: Double, points: [Pt] = [Pt(x: 20, y: 900), Pt(x: 60, y: 940)],
                      shape: MarkShape = .freehand, element: Element? = nil) -> Mark {
        Mark(id: id, points: points, screen: 1, t: start, end: end, shape: shape, element: element)
    }

    func testAMarkBelongsToThePointNearestInTime() {
        let points = [pointEvent(0, t: 1, end: 1.5), pointEvent(1, t: 5, end: 5.2)]
        XCTAssertEqual(DrawAttach.pointIndex(for: mark(1, start: 4, end: 4.5), in: points), 1)
        XCTAssertEqual(DrawAttach.pointIndex(for: mark(2, start: 1.2, end: 1.3), in: points), 0)
        XCTAssertEqual(DrawAttach.pointIndex(for: mark(3, start: 3.25, end: 3.25), in: points), 0, "the earlier point wins a tie")
        XCTAssertNil(DrawAttach.pointIndex(for: mark(4, start: 1, end: 2), in: []))
        let grouped = Builder.marksByPoint([mark(1, start: 4, end: 4.5), mark(2, start: 1.2, end: 1.3), mark(3, start: 5.1, end: 5.5)], points: points)
        XCTAssertEqual(grouped[0]?.map(\.id), [2])
        XCTAssertEqual(grouped[1]?.map(\.id), [1, 3])
    }

    func testCropBoxesStayInsideTheDisplay() {
        let display = CGRect(x: 0, y: 0, width: 1600, height: 1000)
        XCTAssertEqual(Builder.cropRect(center: CGPoint(x: 800, y: 500), display: display), CGRect(x: 350, y: 200, width: 900, height: 600))
        XCTAssertEqual(Builder.cropRect(center: CGPoint(x: 10, y: 990), display: display), CGRect(x: 0, y: 400, width: 900, height: 600))
        let box = Builder.markCropRect(around: CGRect(x: 20, y: 900, width: 40, height: 40), display: display)
        XCTAssertTrue(display.contains(box))
        XCTAssertGreaterThanOrEqual(box.width, 320)
        XCTAssertGreaterThanOrEqual(box.height, 200)
        XCTAssertTrue(box.contains(CGRect(x: 20, y: 900, width: 40, height: 40).insetBy(dx: -Builder.markMargin, dy: -Builder.markMargin).intersection(display)))
    }

    private func writeWhiteFrame(_ url: URL, width: Int, height: Int) throws {
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        XCTAssertTrue(Screen.write(try XCTUnwrap(context.makeImage()), to: url))
    }

    /// The red, green and blue values of a JPEG, three per pixel, row by row, with its size.
    private func pixels(of url: URL) throws -> (values: [Int], width: Int, height: Int) {
        let rep = try XCTUnwrap(NSBitmapImageRep(data: Data(contentsOf: url)))
        let bytes = try XCTUnwrap(rep.bitmapData)
        var values: [Int] = []
        for y in 0..<rep.pixelsHigh {
            for x in 0..<rep.pixelsWide {
                let offset = y * rep.bytesPerRow + x * rep.samplesPerPixel
                values.append(Int(bytes[offset]))
                values.append(Int(bytes[offset + 1]))
                values.append(Int(bytes[offset + 2]))
            }
        }
        return (values, rep.pixelsWide, rep.pixelsHigh)
    }

    /// How many pixels differ by more than 30 in some colour from the control. No colour guessing: the JPEG may wash the gold out,
    /// but a drawn mark still changes many pixels, and no mark changes none.
    private func differences(from control: [Int], in image: [Int]) -> Int {
        guard control.count == image.count else { return Int.max }
        var count = 0
        for pixel in 0..<(image.count / 3) {
            let base = pixel * 3
            let changed = abs(image[base] - control[base]) > 30 || abs(image[base + 1] - control[base + 1]) > 30
                || abs(image[base + 2] - control[base + 2]) > 30
            if changed { count += 1 }
        }
        return count
    }

    /// The same point's crop cut again with the given marks (it overwrites the crop file), read back.
    private func cropPixels(_ sample: Recording, marks: [Mark]) throws -> [Int] {
        let name = try XCTUnwrap(Builder.crop(sample.events.points[0], frames: sample.events.frames, dir: sample.folder, marks: marks))
        return try pixels(of: sample.folder.appendingPathComponent(name)).values
    }

    private struct Recording {
        var folder: URL
        var events: SessionEvents
        var words: [Word]
    }

    /// One point at the middle of a 1600 by 1000 display. Mark 1 is a circle round it, mark 2 a stroke in a far corner.
    private func recording(marks: [Mark]? = nil) throws -> Recording {
        let folder = try temporaryFolder()
        try writeWhiteFrame(folder.appendingPathComponent("frames/001.jpg"), width: 1600, height: 1000)
        let frame = Frame(file: "frames/001.jpg", t: 1, display: Rect(CGRect(x: 0, y: 0, width: 1600, height: 1000)), scale: 1, reason: "dwell")
        let circleMark = mark(1, start: 1.2, end: 1.6, points: arc(center: Pt(x: 800, y: 500), radius: 60, sweep: 6.2),
                              shape: .ellipse(Rect(CGRect(x: 740, y: 440, width: 120, height: 120))),
                              element: Element(role: "AXButton", subrole: nil, title: "Save", label: nil, value: nil, help: nil,
                                               identifier: nil, frame: nil, path: []))
        let cornerMark = mark(2, start: 1.3, end: 1.4)
        let events = SessionEvents(started: Date(), duration: 3, samples: [], points: [pointEvent(0, t: 1, end: 1.5, frame: "frames/001.jpg")],
                                   frames: [frame], marks: marks ?? [circleMark, cornerMark])
        let words = [Word(text: "Fix", start: 1.0, end: 1.2), Word(text: "this.", start: 1.2, end: 1.4)]
        return Recording(folder: folder, events: events, words: words)
    }

    func testCropOverlappingAMarkGetsTheMarkInGoldAndALoneMarkMakesANewCrop() throws {
        let sample = try recording()
        let output = Builder.build(dir: sample.folder, events: sample.events, words: sample.words)
        let cropFile = sample.folder.appendingPathComponent(try XCTUnwrap(output.crops[0]))
        let marked = try pixels(of: cropFile)
        let control = try cropPixels(sample, marks: [])
        XCTAssertGreaterThan(differences(from: control, in: marked.values), 50, "the circle is burned into the crop")
        XCTAssertEqual(Array(output.markCrops.keys), [2], "only the mark that no crop shows gets its own crop")
        let lone = sample.folder.appendingPathComponent(try XCTUnwrap(output.markCrops[2]))
        XCTAssertTrue(FileManager.default.fileExists(atPath: lone.path))
        // The frame is plain white, so a lone crop with no mark would be white all over.
        let loneImage = try pixels(of: lone)
        let white = [Int](repeating: 255, count: loneImage.values.count)
        XCTAssertGreaterThan(differences(from: white, in: loneImage.values), 20)
    }

    func testAMarkOutsideTheCropBoxChangesNothing() throws {
        let sample = try recording()
        try FileManager.default.createDirectory(at: sample.folder.appendingPathComponent("crops"), withIntermediateDirectories: true)
        let control = try cropPixels(sample, marks: [])
        let withFarMark = try cropPixels(sample, marks: [mark(2, start: 1.3, end: 1.4)])
        XCTAssertEqual(differences(from: control, in: withFarMark), 0)
    }

    func testMarksOfAnotherPointAreNotDrawnOnThisCrop() throws {
        var sample = try recording()
        sample.events.points.append(pointEvent(1, t: 20, end: 20.5, at: Pt(x: 300, y: 300), frame: "frames/001.jpg"))
        let lateCircle = mark(1, start: 20, end: 20.2, points: arc(center: Pt(x: 800, y: 500), radius: 60, sweep: 6.2),
                              shape: .ellipse(Rect(CGRect(x: 740, y: 440, width: 120, height: 120))))
        sample.events.marks = [lateCircle]
        let output = Builder.build(dir: sample.folder, events: sample.events, words: sample.words)
        let built = try pixels(of: sample.folder.appendingPathComponent(try XCTUnwrap(output.crops[0]))).values
        let control = try cropPixels(sample, marks: [])
        XCTAssertEqual(differences(from: control, in: built), 0, "a mark of another point is not on this crop")
    }

    func testAMarkWithNoFrameOnItsDisplayMakesNoCropButStillGetsAnItemLine() throws {
        var sample = try recording()
        sample.events.marks = [mark(1, start: 1.2, end: 1.3, points: [Pt(x: 5000, y: 5000), Pt(x: 5050, y: 5050)])]
        let output = Builder.build(dir: sample.folder, events: sample.events, words: sample.words)
        XCTAssertTrue(output.markCrops.isEmpty)
        XCTAssertTrue(output.markdown.contains("drawn near: (nothing found)"), output.markdown)
    }

    func testItemTextNamesWhatWasCircledAndPointedAt() {
        let button = Element(role: "AXButton", subrole: nil, title: "Save changes", label: nil, value: nil, help: nil,
                             identifier: nil, frame: nil, path: [])
        let field = Element(role: "AXTextField", subrole: nil, title: nil, label: "Email", value: nil, help: nil,
                            identifier: nil, frame: nil, path: [])
        let table = Element(role: "AXGroup", subrole: nil, title: nil, label: nil, value: "Orders table", help: nil,
                            identifier: nil, frame: nil, path: [])
        let box = Rect(CGRect(x: 0, y: 0, width: 50, height: 50))
        XCTAssertEqual(MarkText.line(for: mark(1, start: 0, end: 1, shape: .ellipse(box), element: button)), "circled: \"Save changes\" button")
        XCTAssertEqual(MarkText.line(for: mark(2, start: 0, end: 1, shape: .arrow(from: Pt(x: 0, y: 0), to: Pt(x: 9, y: 9)), element: field)),
                       "arrow to: \"Email\" text field")
        XCTAssertEqual(MarkText.line(for: mark(3, start: 0, end: 1, element: table)), "drawn near: Orders table")
        XCTAssertEqual(MarkText.line(for: mark(4, start: 0, end: 1)), "drawn near: (nothing found)")
        XCTAssertEqual(MarkText.line(for: mark(5, start: 0, end: 1, shape: .ellipse(box))), "circled: (nothing found)")
    }

    func testTheItemListsEachMarkOfItsOwnPointsAndTheLoneMarkCrop() throws {
        let sample = try recording()
        _ = Builder.build(dir: sample.folder, events: sample.events, words: sample.words)
        let part = Split.Part(words: sample.words, points: sample.events.points)
        var crops: [URL] = []
        let lines = Items.markLines(part, number: 1, events: sample.events, dir: sample.folder, crops: &crops)
        XCTAssertEqual(lines.first, "")
        XCTAssertEqual(lines[1], "Marked on screen:")
        XCTAssertEqual(lines[2], "- circled: \"Save\" button")
        XCTAssertTrue(lines[3].hasPrefix("- drawn near: (nothing found); crop `"), lines[3])
        XCTAssertEqual(crops.map(\.lastPathComponent), ["mark-02.jpg"])
        var otherCrops: [URL] = []
        let other = Split.Part(words: [], points: [pointEvent(7, t: 50, end: 51)])
        XCTAssertEqual(Items.markLines(other, number: 2, events: sample.events, dir: sample.folder, crops: &otherCrops), [])
    }

    func testMarksAreSavedInTheEventsFileAndOlderFilesStillLoad() throws {
        let sample = try recording()
        let data = try JSONEncoder.pretty.encode(sample.events)
        let loaded = try JSONDecoder.iso.decode(SessionEvents.self, from: data)
        XCTAssertEqual(loaded.marks, sample.events.marks)
        var older = sample.events
        older.marks = nil
        let olderLoaded = try JSONDecoder.iso.decode(SessionEvents.self, from: JSONEncoder.pretty.encode(older))
        XCTAssertNil(olderLoaded.marks)
    }

    func testTidyShapesIsOnUntilTheUserTurnsItOff() {
        let key = "tidyShapes"
        let saved = UserDefaults.standard.object(forKey: key)
        defer {
            if let saved { UserDefaults.standard.set(saved, forKey: key) } else { UserDefaults.standard.removeObject(forKey: key) }
        }
        UserDefaults.standard.removeObject(forKey: key)
        XCTAssertTrue(Prefs.tidyShapes)
        UserDefaults.standard.set(false, forKey: key)
        XCTAssertFalse(Prefs.tidyShapes)
        guard case .flag(let defaultValue)? = WebBridge.allowedSettings.first(where: { $0.key == key })?.kind else {
            return XCTFail("tidyShapes is not an allowed setting")
        }
        XCTAssertTrue(defaultValue)
    }

    func testThePillSaysDrawingOnlyWhileOptionIsHeldDuringARecording() {
        var events = WebEvents()
        XCTAssertEqual(events.recording(phase: "recording", pointCount: 1).count, 1)
        XCTAssertTrue(events.recording(phase: "recording", pointCount: 1).isEmpty)
        let drawing = events.recording(phase: "recording", pointCount: 1, drawing: true)
        XCTAssertEqual(drawing.first?.data["drawing"] as? Bool, true)
        let done = events.recording(phase: "recording", pointCount: 1)
        XCTAssertEqual(done.count, 1)
        XCTAssertNil(done.first?.data["drawing"])
        XCTAssertTrue(WebHost.recordingSnapshot(phase: .recording(Date()), pointCount: 0, pickerOpen: false, drawing: true).drawing)
        XCTAssertFalse(WebHost.recordingSnapshot(phase: .idle, pointCount: 0, pickerOpen: false, drawing: true).drawing)
    }
}

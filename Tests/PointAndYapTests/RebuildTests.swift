import XCTest
import AppKit
@testable import PointAndYap

/// `Pointroo --rebuild`: made-up events and a small generated frame in a temporary folder; nothing from the user's folders.
final class RebuildTests: XCTestCase {
    override class func setUp() { _ = PointAndYapTests.root }

    private func temporaryFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("rebuild-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("frames"), withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return folder
    }

    private func writeFrame(_ url: URL) throws {
        let context = try XCTUnwrap(CGContext(data: nil, width: 1600, height: 1000, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 1600, height: 1000))
        XCTAssertTrue(Screen.write(try XCTUnwrap(context.makeImage()), to: url))
    }

    private func writeEvents(to folder: URL) throws {
        try writeFrame(folder.appendingPathComponent("frames/001.jpg"))
        let frame = Frame(file: "frames/001.jpg", t: 1, display: Rect(CGRect(x: 0, y: 0, width: 1600, height: 1000)), scale: 1, reason: "dwell")
        let element = Element(role: "AXButton", title: "Save", path: ["AXApplication 'Sample'"])
        let points = [
            PointEvent(index: 0, t: 1, end: 2, at: Pt(x: 800, y: 500), kind: "dwell", app: "Front", bundleID: nil, window: nil, url: nil,
                       element: element, frame: "frames/001.jpg"),
            PointEvent(index: 1, t: 2.5, end: 3.5, at: Pt(x: 900, y: 520), kind: "dwell", app: "Front", bundleID: nil, window: nil, url: nil,
                       element: element, frame: "frames/001.jpg"),
        ]
        let events = SessionEvents(started: Date(), duration: 4, samples: [], points: points, frames: [frame], marks: nil)
        try JSONEncoder.pretty.encode(events).write(to: folder.appendingPathComponent("events.json"))
    }

    private func writeWords(to folder: URL) throws {
        let words = [Word(text: "Fix", start: 1.0, end: 1.3), Word(text: "this", start: 1.4, end: 1.7), Word(text: "button.", start: 1.8, end: 3.0)]
        try JSONEncoder.pretty.encode(words).write(to: folder.appendingPathComponent("transcript.json"))
    }

    func testMissingTranscriptGivesCodeOneAndWritesNothing() throws {
        let folder = try temporaryFolder()
        try writeEvents(to: folder)
        let result = Rebuild.run(dir: folder)
        XCTAssertEqual(result.code, 1)
        XCTAssertEqual(result.text, "Pointroo: no transcript.json in \(folder.path)")
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("session.md").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("crops").path))
    }

    func testMissingEventsGivesCodeOne() throws {
        let folder = try temporaryFolder()
        let result = Rebuild.run(dir: folder)
        XCTAssertEqual(result.code, 1)
        XCTAssertTrue(result.text.contains("no events.json"), result.text)
    }

    func testGoodFolderWritesSessionAndCropsAndPrintsItemBody() throws {
        let folder = try temporaryFolder()
        try writeEvents(to: folder)
        try writeWords(to: folder)
        let frameBefore = try Data(contentsOf: folder.appendingPathComponent("frames/001.jpg"))
        let result = Rebuild.run(dir: folder)
        XCTAssertEqual(result.code, 0, result.text)
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("session.md").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("crops/01.jpg").path))
        XCTAssertTrue(result.text.contains("# Pointroo session"), result.text)
        XCTAssertTrue(result.text.contains("Item 1 body:"), result.text)
        XCTAssertTrue(result.text.contains("Pictures: one each time"), result.text)
        XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent("frames/001.jpg")), frameBefore, "frames are never rewritten")
    }

    func testRebuildLeavesTheQueueAndTheFolderStateAlone() throws {
        let folder = try temporaryFolder()
        try writeEvents(to: folder)
        try writeWords(to: folder)
        let queueBefore = Items.all().map(\.id)
        let rootBefore = (try? FileManager.default.contentsOfDirectory(atPath: Paths.root.path)) ?? []
        _ = Rebuild.run(dir: folder)
        XCTAssertEqual(Items.all().map(\.id), queueBefore)
        XCTAssertEqual((try? FileManager.default.contentsOfDirectory(atPath: Paths.root.path)) ?? [], rootBefore)
        for name in ["route.json", "suggest.json", "wake.json", "state.json"] {
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent(name).path), name)
        }
    }
}

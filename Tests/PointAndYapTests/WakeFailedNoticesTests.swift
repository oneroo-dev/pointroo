import XCTest
@testable import PointAndYap

/// R47: a recording whose Claude session could not be woken shows a notice while it still has an open item. Every folder is in a
/// temporary folder that the test passes in.
final class WakeFailedNoticesTests: XCTestCase {
    private var root: URL!
    private var folder: URL!
    private var suiteName = ""
    private var defaults: UserDefaults!
    private let now = Date(timeIntervalSince1970: 200_000)

    override class func setUp() { _ = PointAndYapTests.root }

    override func setUpWithError() throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent("wake-failed-\(UUID().uuidString)")
        root = base.appendingPathComponent("sessions")
        folder = base.appendingPathComponent("support")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        suiteName = "WakeFailedNoticesTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: root.deletingLastPathComponent())
        defaults.removePersistentDomain(forName: suiteName)
    }

    /// A recording with one item (open unless `done`) and a wake.json with the result, made `ago` seconds before `now`.
    @discardableResult
    private func recording(_ name: String, result: String, ago: TimeInterval = 3600, done: Bool = false, project: String = "Tinkeroo") throws -> URL {
        let directory = root.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let events = SessionEvents(started: now, duration: 3, samples: [], points: [], frames: [])
        try JSONEncoder.pretty.encode(events).write(to: directory.appendingPathComponent("events.json"))
        let words = [Word(text: "Fix", start: 0, end: 0.5), Word(text: "this", start: 0.5, end: 1)]
        try JSONEncoder().encode(words).write(to: directory.appendingPathComponent("transcript.json"))
        let wake = WakeRecord(project: project, target: nil, name: nil, pid: nil, at: now.addingTimeInterval(-ago), result: result)
        try JSONEncoder.pretty.encode(wake).write(to: SessionWake.wakeURL(directory))
        if done {
            let state = ItemState(source: "session", items: ["1": ItemState.Entry(status: "done", by: "claude", at: now, note: "ok")])
            XCTAssertTrue(Items.writeState(state, directory))
        }
        return directory
    }

    private func list() -> [WakeFailedNotices.Entry] { WakeFailedNotices.list(root: root, now: now) }

    func testNoOwnerIsANoSessionEntry() throws {
        try recording("2026-11-30_100000", result: "no owner")
        let entries = list()
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries[0].id, "wake:2026-11-30_100000")
        XCTAssertEqual(entries[0].itemId, "2026-11-30_100000#1")
        XCTAssertEqual(entries[0].project, "Tinkeroo")
        XCTAssertEqual(entries[0].reason, "no-session")
        XCTAssertEqual(entries[0].at, now.addingTimeInterval(-3600))
    }

    func testAFailedSendIsANoSessionEntry() throws {
        try recording("a", result: "failed: could not connect: refused")
        XCTAssertEqual(list().map(\.reason), ["no-session"])
    }

    func testAnOldClaudeCodeIsATooOldEntry() throws {
        try recording("a", result: "claude code too old for wake (needs 2.1.224+)")
        XCTAssertEqual(list().map(\.reason), ["too-old"])
    }

    func testSentAndListeningMakeNoEntry() throws {
        try recording("a", result: "sent")
        try recording("b", result: "listening")
        XCTAssertTrue(list().isEmpty)
    }

    func testARecordingOlderThanADayMakesNoEntry() throws {
        try recording("old", result: "no owner", ago: 24 * 3600 + 60)
        try recording("fresh", result: "no owner", ago: 23 * 3600)
        XCTAssertEqual(list().map(\.id), ["wake:fresh"])
    }

    func testARecordingWithNoOpenItemMakesNoEntry() throws {
        try recording("done", result: "no owner", done: true)
        XCTAssertTrue(list().isEmpty)
    }

    func testNewestFirst() throws {
        try recording("a", result: "no owner", ago: 7200)
        try recording("b", result: "no owner", ago: 60)
        XCTAssertEqual(list().map(\.id), ["wake:b", "wake:a"])
    }

    func testIdentifiersLeaveOutSeenWakes() {
        let ids = Notices.identifiers(items: [], questions: [], seen: ["wake:a"], wakeFailedIds: ["wake:a", "wake:b"])
        XCTAssertEqual(ids, ["wake:b"])
    }

    private func bridge() -> WebBridge {
        WebBridge(defaults: defaults, loadItems: { [] }, loadProjects: { [] }, loadLive: { [] },
                  now: { self.now },
                  loadQuestions: { _ in [] },
                  noticeStore: NoticeStore(folder: folder),
                  autoRunNotices: AutoRunNotices(folder: folder),
                  wakeFailedRoot: root)
    }

    private func result(_ subject: WebBridge, _ method: String, _ params: [String: Any] = [:]) throws -> [String: Any] {
        let reply = try T1Support.replyObject(subject.handle(message: ["id": 1, "method": method, "params": params]))
        return try XCTUnwrap(reply["result"] as? [String: Any], "\(reply)")
    }

    func testNoticesListShowsTheWakeFailedShape() throws {
        try recording("a", result: "claude code too old for wake (needs 2.1.224+)")
        let list = try XCTUnwrap(result(bridge(), "notices.list")["notices"] as? [[String: Any]])
        XCTAssertEqual(list.count, 1)
        XCTAssertEqual(list[0]["kind"] as? String, "wakeFailed")
        XCTAssertEqual(list[0]["id"] as? String, "wake:a")
        XCTAssertEqual(list[0]["itemId"] as? String, "a#1")
        XCTAssertEqual(list[0]["project"] as? String, "Tinkeroo")
        XCTAssertEqual(list[0]["reason"] as? String, "too-old")
        XCTAssertEqual(list[0]["at"] as? String, ISO8601DateFormatter().string(from: now.addingTimeInterval(-3600)))
        XCTAssertEqual(Set(list[0].keys), ["kind", "id", "itemId", "project", "reason", "at"])
    }

    func testNoticesSeenMarksAWakeIdAndIgnoresUnknownOnes() throws {
        try recording("a", result: "no owner")
        let subject = bridge()
        let marked = try result(subject, "notices.seen", ["ids": ["wake:a", "wake:missing"]])
        XCTAssertEqual(marked["seen"] as? Int, 1)
        XCTAssertEqual(NoticeStore(folder: folder).seenIds(), ["wake:a"])
        let list = try XCTUnwrap(result(subject, "notices.list")["notices"] as? [[String: Any]])
        XCTAssertTrue(list.isEmpty)
    }
}

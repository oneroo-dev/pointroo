import XCTest
@testable import PointAndYap

/// R36: the auto runs that ended are kept in a file, appended when a run finishes, and shown as notices (notices.list, notices.seen,
/// notices.changed). Every file is in a temporary folder.
final class AutoRunNoticesTests: XCTestCase {
    private var folder: URL!
    private var suiteName = ""
    private var defaults: UserDefaults!

    override class func setUp() { _ = PointAndYapTests.root }

    override func setUp() {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("autorun-notices-\(UUID().uuidString)")
        suiteName = "AutoRunNoticesTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: suiteName)
    }

    private func entry(_ folderPath: String = "/work/shop", at seconds: TimeInterval, exitCode: Int32 = 0, cost: Double? = nil) -> AutoRunNotices.Entry {
        AutoRunNotices.Entry(folder: folderPath, project: URL(fileURLWithPath: folderPath).lastPathComponent,
                             endedAt: Date(timeIntervalSince1970: seconds), exitCode: exitCode, cost: cost)
    }

    private func bridge(autoRuns: AutoRunNotices) -> WebBridge {
        WebBridge(defaults: defaults, loadItems: { [] }, loadProjects: { [] }, loadLive: { [] },
                  now: { Date(timeIntervalSince1970: 1000) },
                  loadQuestions: { _ in [] },
                  noticeStore: NoticeStore(folder: folder),
                  autoRunNotices: autoRuns)
    }

    private func result(_ subject: WebBridge, _ method: String, _ params: [String: Any] = [:]) throws -> [String: Any] {
        let reply = try T1Support.replyObject(subject.handle(message: ["id": 1, "method": method, "params": params]))
        return try XCTUnwrap(reply["result"] as? [String: Any], "\(reply)")
    }

    func testAppendKeepsNewestFirstAndSavesToTheFile() {
        let store = AutoRunNotices(folder: folder)
        XCTAssertTrue(store.entries().isEmpty)
        XCTAssertTrue(store.append(entry(at: 100)))
        XCTAssertTrue(store.append(entry("/work/blog", at: 200, exitCode: 1, cost: 0.5)))
        let list = store.entries()
        XCTAssertEqual(list.map(\.id), ["autorun:/work/blog:200", "autorun:/work/shop:100"])
        XCTAssertEqual(list[0].project, "blog")
        XCTAssertEqual(list[0].exitCode, 1)
        XCTAssertEqual(list[0].cost, 0.5)
        XCTAssertNil(list[1].cost)
        XCTAssertEqual(store.file.lastPathComponent, "autoruns-ended.json")
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("autoruns-ended.json").path))
    }

    func testOnlyTheNewestFiftyAreKept() {
        let store = AutoRunNotices(folder: folder)
        for second in 1...55 { store.append(entry(at: TimeInterval(second))) }
        let list = store.entries()
        XCTAssertEqual(list.count, AutoRunNotices.limit)
        XCTAssertEqual(list.first?.id, "autorun:/work/shop:55")
        XCTAssertEqual(list.last?.id, "autorun:/work/shop:6")
    }

    func testABrokenFileReadsAsEmpty() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: folder.appendingPathComponent("autoruns-ended.json"))
        XCTAssertTrue(AutoRunNotices(folder: folder).entries().isEmpty)
    }

    private func finishARun(exitCode: Int32, output: String, store: AutoRunNotices) throws {
        var clock = Date(timeIntervalSince1970: 1000)
        var scheduled: [@Sendable () -> Void] = []
        var finishers: [@Sendable (AutoStartRunner.Outcome) -> Void] = []
        let runner = AutoStartRunner(
            options: { AutoStart.Options(agent: "claude") },
            findCLI: { URL(fileURLWithPath: "/fake/bin/claude") },
            liveSessionExists: { _ in false },
            hasOpenItems: { _ in true },
            start: { _, finish in
                finishers.append(finish)
                return AutoStartRunner.Stopper(terminate: {}, kill: {})
            },
            schedule: { _, work in scheduled.append(work) },
            now: { clock },
            log: { _ in },
            folderExists: { _ in true },
            projectName: { URL(fileURLWithPath: $0).lastPathComponent },
            onEnded: { _ = store.append($0) })
        runner.routed(folder: "/work/shop")
        clock = clock.addingTimeInterval(20)
        let due = scheduled
        scheduled = []
        for work in due { work() }
        clock = clock.addingTimeInterval(30)
        let finish = try XCTUnwrap(finishers.first)
        finish(AutoStartRunner.Outcome(exitCode: exitCode, output: output))
    }

    func testFinishAppendsAnEntryWithTheCost() throws {
        let store = AutoRunNotices(folder: folder)
        try finishARun(exitCode: 0, output: #"{"total_cost_usd":0.42}"#, store: store)
        let saved = try XCTUnwrap(store.entries().first)
        XCTAssertEqual(saved.folder, AutoStart.key(for: "/work/shop"))
        XCTAssertEqual(saved.project, "shop")
        XCTAssertEqual(saved.exitCode, 0)
        XCTAssertEqual(saved.cost, 0.42)
        XCTAssertEqual(saved.endedAt, Date(timeIntervalSince1970: 1050))
        XCTAssertEqual(saved.startedAt, Date(timeIntervalSince1970: 1020), "the run started when the 20 second wait was over")
        XCTAssertEqual(saved.id, "autorun:\(AutoStart.key(for: "/work/shop")):1050")
    }

    func testFinishWithAnErrorAndNoCostKeepsTheCostEmpty() throws {
        let store = AutoRunNotices(folder: folder)
        try finishARun(exitCode: 1, output: "no json here", store: store)
        let saved = try XCTUnwrap(store.entries().first)
        XCTAssertEqual(saved.exitCode, 1)
        XCTAssertNil(saved.cost)
    }

    func testIdentifiersIncludeAnUnseenAutoRunAndNotASeenOne() {
        let ids = Notices.identifiers(items: [], questions: [], seen: ["autorun:/work/blog:200"],
                                      autoRunIds: ["autorun:/work/shop:100", "autorun:/work/blog:200"])
        XCTAssertEqual(ids, ["autorun:/work/shop:100"])
    }

    func testNoticesListShowsAnAutoRunWithTheCostOmittedWhenNil() throws {
        let store = AutoRunNotices(folder: folder)
        store.append(entry(at: 100, cost: 0.42))
        store.append(entry("/work/blog", at: 200, exitCode: 1))
        let reply = try result(bridge(autoRuns: store), "notices.list")
        let list = try XCTUnwrap(reply["notices"] as? [[String: Any]])
        XCTAssertEqual(list.map { $0["id"] as? String }, ["autorun:/work/blog:200", "autorun:/work/shop:100"], "newest first")
        XCTAssertEqual(list[0]["kind"] as? String, "autoRun")
        XCTAssertEqual(list[0]["project"] as? String, "blog")
        XCTAssertEqual(list[0]["folder"] as? String, "/work/blog")
        XCTAssertEqual(list[0]["exitCode"] as? Int, 1)
        XCTAssertEqual(list[0]["endedAt"] as? String, ISO8601DateFormatter().string(from: Date(timeIntervalSince1970: 200)))
        XCTAssertNil(list[0]["cost"], "no cost key when the run had none")
        XCTAssertNil(list[0]["startedAt"], "no startedAt key when the start is not known")
        XCTAssertEqual(list[1]["cost"] as? Double, 0.42)
    }

    func testNoticesListSendsStartedAtWhenTheEntryHasOne() throws {
        let store = AutoRunNotices(folder: folder)
        store.append(AutoRunNotices.Entry(folder: "/work/shop", project: "shop", startedAt: Date(timeIntervalSince1970: 40),
                                          endedAt: Date(timeIntervalSince1970: 100), exitCode: 0, cost: nil))
        let list = try XCTUnwrap(result(bridge(autoRuns: store), "notices.list")["notices"] as? [[String: Any]])
        XCTAssertEqual(list[0]["startedAt"] as? String, ISO8601DateFormatter().string(from: Date(timeIntervalSince1970: 40)))
        XCTAssertEqual(list[0]["endedAt"] as? String, ISO8601DateFormatter().string(from: Date(timeIntervalSince1970: 100)))
    }

    func testAnEntrySavedByAnOlderAppReadsBackWithoutAStart() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let old = #"[{"id":"autorun:/work/shop:100","folder":"/work/shop","project":"shop","endedAt":"1970-01-01T00:01:40Z","exitCode":0}]"#
        try Data(old.utf8).write(to: folder.appendingPathComponent("autoruns-ended.json"))
        let saved = try XCTUnwrap(AutoRunNotices(folder: folder).entries().first)
        XCTAssertNil(saved.startedAt)
        XCTAssertEqual(saved.endedAt, Date(timeIntervalSince1970: 100))
    }

    func testNoticesSeenMarksAnAutoRunSeenAndIgnoresUnknownIds() throws {
        let store = AutoRunNotices(folder: folder)
        store.append(entry(at: 100))
        let subject = bridge(autoRuns: store)
        let reply = try result(subject, "notices.seen", ["ids": ["autorun:/work/shop:100", "autorun:/nowhere:1"]])
        XCTAssertEqual(reply["seen"] as? Int, 1)
        XCTAssertEqual(NoticeStore(folder: folder).seenIds(), ["autorun:/work/shop:100"])
        let list = try XCTUnwrap(result(subject, "notices.list")["notices"] as? [[String: Any]])
        XCTAssertTrue(list.isEmpty)
    }
}

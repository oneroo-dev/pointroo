import XCTest
@testable import PointAndYap

final class SessionWakeRecentTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("wake-recent-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
    }

    private func entry(pid: Int, host: String? = nil, status: String? = nil,
                       updatedAt: Double? = nil, statusUpdatedAt: Double? = nil) -> ClaudeSessionEntry {
        ClaudeSessionEntry(pid: pid, sessionId: "session-\(pid)", hostSessionId: host, name: "shop",
                           messagingSocketPath: "/tmp/cc-socks/x.sock", status: status, cwd: nil,
                           updatedAt: updatedAt, statusUpdatedAt: statusUpdatedAt, entrypoint: nil)
    }

    private func owner(_ entries: [ClaudeSessionEntry]) -> ClaudeSessionEntry? {
        SessionWake.owner(for: "shop", path: "/work/shop", entries: entries, owners: [:], socketCheck: { _ in true })
    }

    func testTheMoreRecentlyActiveDesktopSessionWinsEvenWithALowerPid() {
        let older = entry(pid: 90, host: "local_a", updatedAt: 1_000)
        let recent = entry(pid: 10, host: "local_b", updatedAt: 2_000)
        XCTAssertEqual(owner([older, recent])?.pid, 10)
        XCTAssertEqual(owner([recent, older])?.pid, 10)
    }

    func testLastActiveUsesTheLaterOfTheTwoTimes() {
        let first = entry(pid: 1, host: "local_a", updatedAt: 1_000, statusUpdatedAt: 5_000)
        let second = entry(pid: 2, host: "local_b", updatedAt: 3_000, statusUpdatedAt: 2_000)
        XCTAssertEqual(first.lastActive, 5_000)
        XCTAssertEqual(owner([second, first])?.pid, 1)
    }

    func testDesktopStillBeatsAMoreRecentCommandLineSession() {
        let desktop = entry(pid: 1, host: "local_a", updatedAt: 1_000)
        let commandLine = entry(pid: 2, updatedAt: 9_000)
        XCTAssertEqual(owner([commandLine, desktop])?.pid, 1)
    }

    func testEqualLastActiveFallsBackToIdleThenPid() {
        let busy = entry(pid: 9, status: "busy", updatedAt: 1_000)
        let idle = entry(pid: 1, status: "idle", updatedAt: 1_000)
        XCTAssertEqual(owner([busy, idle])?.pid, 1)
        let low = entry(pid: 3, updatedAt: 1_000)
        let high = entry(pid: 8, updatedAt: 1_000)
        XCTAssertEqual(owner([low, high])?.pid, 8)
    }

    func testMissingTimesCountAsZero() {
        let none = entry(pid: 50)
        XCTAssertEqual(none.lastActive, 0)
        let dated = entry(pid: 5, updatedAt: 1)
        XCTAssertEqual(owner([none, dated])?.pid, 5)
        XCTAssertEqual(owner([entry(pid: 4), entry(pid: 6)])?.pid, 6)
    }

    func testTheRegistryFileTimesAndEntrypointAreRead() throws {
        let json = #"{"pid":7,"sessionId":"s","name":"Pointroo","updatedAt":1796100451426,"status":"busy","statusUpdatedAt":1796100451500,"entrypoint":"claude-desktop"}"#
        try json.write(to: folder.appendingPathComponent("7.json"), atomically: true, encoding: .utf8)
        let read = try XCTUnwrap(SessionWake.entries(in: folder).first)
        XCTAssertEqual(read.updatedAt, 1796100451426)
        XCTAssertEqual(read.statusUpdatedAt, 1796100451500)
        XCTAssertEqual(read.entrypoint, "claude-desktop")
        XCTAssertEqual(read.lastActive, 1796100451500)
    }

    func testAppNameIsTheFirstAppPartOfTheFirstProcessThatHasOne() {
        let parents = [100: 90, 90: 80, 80: 1]
        let paths = [
            100: "/usr/local/bin/node",
            90: "/Applications/Claude Account 2.app/Contents/Frameworks/Claude Helper.app/Contents/MacOS/Claude Helper",
            80: "/Applications/Claude.app/Contents/MacOS/Claude",
        ]
        let name = SessionApp.appName(forPid: 100, parent: { parents[$0] }, path: { paths[$0] })
        XCTAssertEqual(name, "Claude Account 2")
    }

    func testAppNameStartsAtTheSessionProcessItself() {
        let name = SessionApp.appName(forPid: 100, parent: { _ in nil },
                                      path: { _ in "/Applications/Claude.app/Contents/MacOS/Claude" })
        XCTAssertEqual(name, "Claude")
    }

    func testAppNameIsNilWhenNoAppIsWithinEightStepsOrTheChainEnds() {
        var visited: [Int] = []
        let deep = SessionApp.appName(forPid: 100, parent: { $0 + 1 }, path: { pid in
            visited.append(pid)
            return pid == 109 ? "/Applications/Far.app/Contents/MacOS/Far" : "/usr/bin/tool"
        })
        XCTAssertNil(deep)
        XCTAssertEqual(visited.count, 8)

        let ends = SessionApp.appName(forPid: 100, parent: { _ in nil }, path: { _ in "/usr/bin/tool" })
        XCTAssertNil(ends)
        let reachesLaunchd = SessionApp.appName(forPid: 100, parent: { $0 == 100 ? 1 : nil }, path: { _ in "/usr/bin/tool" })
        XCTAssertNil(reachesLaunchd)
    }

    func testAppNameHandlesPythonApp() {
        let path = "/Library/Frameworks/Python.framework/Versions/3.12/Resources/Python.app/Contents/MacOS/Python"
        XCTAssertEqual(SessionApp.appName(forPid: 5, parent: { _ in nil }, path: { _ in path }), "Python")
    }

    func testAnOldWakeRecordWithoutAppStillDecodes() throws {
        let json = #"{"project":"shop","target":"local_h","name":"shop","pid":7,"at":"2026-12-01T10:00:00Z","result":"sent"}"#
        let record = try JSONDecoder.iso.decode(WakeRecord.self, from: Data(json.utf8))
        XCTAssertEqual(record.project, "shop")
        XCTAssertNil(record.app)
    }

    func testWakeForRouteWritesTheAppFromTheInjectedLookup() throws {
        let info = RouteInfo(project: "shop", path: "/work/shop", how: "said")
        var askedPids: [Int] = []
        let result = SessionWake.wakeForRoute(info, directory: folder, enabled: true,
                                              entries: [entry(pid: 7, host: "local_h")], owners: [:],
                                              projects: [], listening: [], socketCheck: { _ in true },
                                              sender: { _, _ in },
                                              appLookup: { pid in askedPids.append(pid); return "Claude Account 2" },
                                              log: { _ in })
        XCTAssertEqual(result, "sent")
        XCTAssertEqual(askedPids, [7])
        XCTAssertEqual(SessionWake.readWake(folder)?.app, "Claude Account 2")
    }

    private func apps(_ entries: [ClaudeSessionEntry], names: [Int: String], socketCheck: @escaping (String) -> Bool = { _ in true }) -> Bool {
        SessionWake.showApps(entries: entries, socketCheck: socketCheck, appLookup: { names[$0] })
    }

    func testShowAppsIsTrueForDesktopSessionsInTwoDifferentApps() {
        let entries = [entry(pid: 1, host: "local_a"), entry(pid: 2, host: "local_b")]
        XCTAssertTrue(apps(entries, names: [1: "Claude", 2: "Claude Account 2"]))
    }

    func testShowAppsIsFalseForOneAppOrUnknownApps() {
        let entries = [entry(pid: 1, host: "local_a"), entry(pid: 2, host: "local_b")]
        XCTAssertFalse(apps(entries, names: [1: "Claude", 2: "Claude"]))
        XCTAssertFalse(apps(entries, names: [1: "Claude"]))
        XCTAssertFalse(apps([], names: [:]))
    }

    func testShowAppsIgnoresTerminalSessionsAndUnusableSockets() {
        let terminal = entry(pid: 2)
        let desktop = entry(pid: 1, host: "local_a")
        XCTAssertFalse(apps([desktop, terminal], names: [1: "Claude", 2: "Claude Account 2"]))
        let second = entry(pid: 2, host: "local_b")
        XCTAssertFalse(apps([desktop, second], names: [1: "Claude", 2: "Claude Account 2"], socketCheck: { _ in false }))
        var noSocket = entry(pid: 2, host: "local_b")
        noSocket.messagingSocketPath = nil
        XCTAssertFalse(apps([desktop, noSocket], names: [1: "Claude", 2: "Claude Account 2"]))
    }
}

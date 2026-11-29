import XCTest
@testable import PointAndYap

/// A replay of the real 2026-11-26 case, with made-up names and paths: points in an Electron app and in the Claude desktop
/// app that share one window title, a stale "claude.ai" host on another project, and a project that comes only from the
/// Claude registry.
final class RoutingReplayTests: XCTestCase {
    override class func setUp() { _ = PointAndYapTests.root }

    private let windowTitle = "Tinkeroo \u{00B7} h2-project"
    private let electronUrl = "file:///Users/example/Workspace/tinkeroo/dist/app/index.html#/code/1"

    private func point(url: String?, window: String?, app: String, bundleID: String?) -> PointEvent {
        PointEvent(index: 0, t: 0, end: 1, at: Pt(x: 0, y: 0), kind: "dwell", app: app, bundleID: bundleID,
                   window: window, url: url, element: nil, frame: nil)
    }

    private func electronPoint() -> PointEvent {
        point(url: electronUrl, window: windowTitle, app: "Electron", bundleID: nil)
    }

    private func claudeAppPoint() -> PointEvent {
        point(url: "https://claude.ai/code/x", window: windowTitle, app: "Claude", bundleID: "com.anthropic.claudefordesktop")
    }

    private func replayPoints() -> [PointEvent] {
        [electronPoint(), electronPoint(), claudeAppPoint()]
    }

    private func registryEntry(pid: Int, cwd: String) -> ClaudeSessionEntry {
        ClaudeSessionEntry(pid: pid, sessionId: "session-\(pid)", hostSessionId: nil, name: nil,
                           messagingSocketPath: nil, status: nil, cwd: cwd)
    }

    private func staleProjectsPointroo() -> Project {
        Project(name: "pointroo", path: "/Users/example/Workspace/pointroo", hosts: ["claude.ai"])
    }

    private func knownProjects() -> [Project] {
        Projects.known(file: [staleProjectsPointroo()], live: [],
                       claude: [registryEntry(pid: 1, cwd: "/Users/example/Workspace/tinkeroo")], owners: [:])
    }

    private func temporaryDirectory(_ prefix: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("\(prefix)-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func write(points: [PointEvent], to directory: URL) throws {
        let events = SessionEvents(started: Date(), duration: 1, samples: [], points: points, frames: [])
        try JSONEncoder.pretty.encode(events).write(to: directory.appendingPathComponent("events.json"))
    }

    func testReplayRoutesToTheRegistryProjectByScreen() {
        let known = knownProjects()
        XCTAssertEqual(known.map(\.name), ["pointroo", "tinkeroo"])
        let result = Router.route(words: [], points: replayPoints(), projects: known)
        XCTAssertEqual(result, Router.Result(path: "/Users/example/Workspace/tinkeroo", how: "screen"))
    }

    func testClaudeAppPointAloneGivesNoScreenMatch() {
        let known = knownProjects()
        XCTAssertNil(Router.screenProject([claudeAppPoint()], known))
        XCTAssertNil(Router.route(words: [], points: [claudeAppPoint()], projects: known))
        for project in known { XCTAssertFalse(Router.matches(claudeAppPoint(), project)) }
    }

    func testLearnAfterPickingTheProjectStoresNoClaudeHostAndNoClaudeAppTitle() throws {
        let directory = try temporaryDirectory("replay-learn")
        defer { try? FileManager.default.removeItem(at: directory) }
        let projectsFile = directory.appendingPathComponent("projects.json")
        try write(points: replayPoints(), to: directory)
        let picked = Project(name: "tinkeroo", path: "/Users/example/Workspace/tinkeroo")
        Projects.learn(from: directory, project: picked, file: projectsFile)
        let learned = try XCTUnwrap(Projects.load(from: projectsFile).first { $0.path == picked.path })
        XCTAssertFalse(learned.hosts.contains { $0.lowercased().contains("claude.ai") })
        XCTAssertEqual(learned.hosts, [])
        XCTAssertEqual(learned.titles, [])
    }

    func testLearnFromTheClaudeAppPointAloneStoresNothing() throws {
        let directory = try temporaryDirectory("replay-learn-claude")
        defer { try? FileManager.default.removeItem(at: directory) }
        let projectsFile = directory.appendingPathComponent("projects.json")
        try write(points: [claudeAppPoint()], to: directory)
        let picked = Project(name: "tinkeroo", path: "/Users/example/Workspace/tinkeroo")
        Projects.learn(from: directory, project: picked, file: projectsFile)
        let learned = try XCTUnwrap(Projects.load(from: projectsFile).first { $0.path == picked.path })
        XCTAssertEqual(learned.hosts, [])
        XCTAssertEqual(learned.titles, [])
    }

    func testNestedProjectFolderWinsForTheSamePoints() {
        let nested = Project(name: "dist", path: "/Users/example/Workspace/tinkeroo/dist")
        let outer = Project(name: "tinkeroo", path: "/Users/example/Workspace/tinkeroo")
        let expected = Router.Result(path: nested.path, how: "screen")
        XCTAssertEqual(Router.route(words: [], points: replayPoints(), projects: [staleProjectsPointroo(), outer, nested]), expected)
        XCTAssertEqual(Router.route(words: [], points: replayPoints(), projects: [nested, outer, staleProjectsPointroo()]), expected)
    }
}

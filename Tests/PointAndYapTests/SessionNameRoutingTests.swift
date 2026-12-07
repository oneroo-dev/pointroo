import XCTest
@testable import PointAndYap

/// A session called "Beeproo" in the steeroo folder: shown as Beeproo, and its page (staging.beeproo.com) beats a window title
/// that names another project.
final class SessionNameRoutingTests: XCTestCase {
    override class func setUp() { _ = PointAndYapTests.root }

    private func session(_ name: String, _ cwd: String, pid: Int) -> ClaudeSessionEntry {
        ClaudeSessionEntry(pid: pid, sessionId: "s\(pid)", hostSessionId: nil, name: name, messagingSocketPath: nil, status: nil, cwd: cwd)
    }

    private func point(url: String, window: String) -> PointEvent {
        PointEvent(index: 0, t: 0, end: 1, at: Pt(x: 0, y: 0), kind: "dwell", app: "Dia", bundleID: nil,
                   window: window, url: url, element: nil, frame: nil)
    }

    func testFolderWithOneSessionNameShowsThatName() {
        let claude = [session("Beeproo", "/work/steeroo", pid: 1), session("Beeproo", "/work/steeroo", pid: 2)]
        let known = Projects.known(file: [], live: [], claude: claude, owners: [:])
        XCTAssertEqual(known.map(\.name), ["Beeproo"])
    }

    func testFolderWithSeveralNamesKeepsItsFolderNameAndKeepsShortNamesAsAliases() {
        let claude = [session("Tikroo", "/work/tikroo", pid: 1), session("tikroo - frontend", "/work/tikroo", pid: 2),
                      session("Synquant: title flash, cookie banner, release", "/work/tikroo", pid: 3)]
        let known = Projects.known(file: [], live: [], claude: claude, owners: [:])
        XCTAssertEqual(known.first?.name, "tikroo")
        XCTAssertTrue(known.first?.aliases.contains("tikroo - frontend") ?? false)
        XCTAssertFalse(known.first?.aliases.contains { $0.hasPrefix("Synquant") } ?? true)
    }

    func testPageAddressBeatsWindowTitle() {
        let tikroo = Project(name: "tikroo", path: "/work/tikroo")
        let beeproo = Project(name: "steeroo", path: "/work/steeroo", aliases: ["Beeproo"])
        let pointed = point(url: "https://staging.beeproo.com/", window: "Tikroo: Beeproo: driving\u{2026}")
        let result = Router.route(words: [], points: [pointed], projects: [tikroo, beeproo])
        XCTAssertEqual(result, Router.Result(path: "/work/steeroo", how: "screen"))
    }

    func testWindowTitleStillRoutesWhenTheAddressSaysNothing() {
        let tikroo = Project(name: "tikroo", path: "/work/tikroo")
        let other = Project(name: "other", path: "/work/other")
        let pointed = point(url: "https://example.com/", window: "Tikroo dashboard")
        XCTAssertEqual(Router.route(words: [], points: [pointed], projects: [other, tikroo]), Router.Result(path: "/work/tikroo", how: "screen"))
    }
}

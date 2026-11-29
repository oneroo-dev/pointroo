import Foundation

/// Recordings whose Claude session could not be woken (no session open, or Claude Code too old), found from each recording's
/// `wake.json`. Nothing is stored apart from the "seen" ids: the list is computed, and it only holds recordings from the last
/// 24 hours that still have an open item.
enum WakeFailedNotices {
    /// How far back a failed wake still counts as a notice.
    static let window: TimeInterval = 24 * 3600

    /// Set by the app: shows the kit notice card for a wake that just failed. Only the app sets it (and only while the
    /// kitFloating setting is on), so tests and a setting that is off show nothing.
    @MainActor static var presentsCard: (@MainActor (Entry) -> Void)?

    struct Entry: Equatable {
        var id: String
        var itemId: String
        var project: String
        var reason: String      // no-session or too-old
        var at: Date

        /// The notice the page reads: kind wakeFailed, id, itemId, project (the name), reason and at (ISO date).
        var noticeDictionary: [String: Any] {
            ["kind": "wakeFailed", "id": id, "itemId": itemId, "project": project, "reason": reason,
             "at": ISO8601DateFormatter().string(from: at)]
        }
    }

    /// "wake:<session folder name>".
    static func makeId(folder: String) -> String { "wake:\(folder)" }

    /// The reason a wake result means the item waits: no-session, too-old, or nil for a wake that worked (sent, listening).
    static func reason(forResult result: String) -> String? {
        if result == "no owner" || result.hasPrefix("failed") { return "no-session" }
        if result.hasPrefix("claude code too old") { return "too-old" }
        return nil
    }

    /// The entry for one recording folder, or nil when its wake did not fail, it is older than 24 hours, or it has no open item.
    static func entry(in directory: URL, now: Date = Date()) -> Entry? {
        guard let wake = SessionWake.readWake(directory), let reason = reason(forResult: wake.result) else { return nil }
        guard now.timeIntervalSince(wake.at) <= window else { return nil }
        let items = Items.items(in: directory, state: Items.readState(directory)).items
        guard let open = items.first(where: { $0.status == "open" }) else { return nil }
        var project = wake.project
        if let path = Router.readRoute(directory)?.path, !path.isEmpty { project = Projects.name(for: path) }
        return Entry(id: makeId(folder: directory.lastPathComponent), itemId: open.id, project: project, reason: reason, at: wake.at)
    }

    /// Every failed wake in the last 24 hours with an open item, newest first.
    static func list(root: URL = Paths.root, now: Date = Date()) -> [Entry] {
        let folders = ((try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.hasDirectoryPath && FileManager.default.fileExists(atPath: SessionWake.wakeURL($0).path) }
        let entries = folders.compactMap { entry(in: $0, now: now) }
        return entries.sorted { first, second in
            first.at != second.at ? first.at > second.at : first.id < second.id
        }
    }

    /// Called after a wake was recorded for a recording: when it failed, shows the card (the app sets `presentsCard`).
    static func announce(directory: URL, now: Date = Date()) {
        guard let found = entry(in: directory, now: now) else { return }
        Task { @MainActor in presentsCard?(found) }
    }
}

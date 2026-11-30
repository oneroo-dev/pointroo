import Foundation

/// The auto runs that ended, kept in `autoruns-ended.json` in the app support folder, so the notice card can show them.
/// The file is a JSON list, newest first, and holds at most the newest `limit` entries.
struct AutoRunNotices {
    static let limit = 50

    /// Set by the app: shows the kit notice card for the entry that was just added. Only the app sets it (and only while the
    /// kitFloating setting is on), so tests and a setting that is off show nothing.
    @MainActor static var presentsCard: (@MainActor (Entry) -> Void)?

    struct Entry: Codable, Equatable {
        var id: String
        var folder: String
        var project: String
        /// When the run started (R46). Nil for an entry saved by an older app.
        var startedAt: Date?
        var endedAt: Date
        var exitCode: Int32
        var cost: Double?

        /// "autorun:<folder>:<endedAt as whole seconds since 1970>".
        static func makeId(folder: String, endedAt: Date) -> String {
            "autorun:\(folder):\(Int(endedAt.timeIntervalSince1970))"
        }

        init(folder: String, project: String, startedAt: Date? = nil, endedAt: Date, exitCode: Int32, cost: Double?) {
            self.id = Self.makeId(folder: folder, endedAt: endedAt)
            self.folder = folder
            self.project = project
            self.startedAt = startedAt
            self.endedAt = endedAt
            self.exitCode = exitCode
            self.cost = cost
        }

        /// The notice the page reads: kind autoRun, project (the name), folder, startedAt (ISO date, only when known), endedAt (ISO date), exitCode, and cost only when there is one.
        var noticeDictionary: [String: Any] {
            var out: [String: Any] = ["kind": "autoRun", "id": id, "project": project, "folder": folder,
                                      "endedAt": ISO8601DateFormatter().string(from: endedAt), "exitCode": Int(exitCode)]
            if let startedAt { out["startedAt"] = ISO8601DateFormatter().string(from: startedAt) }
            if let cost { out["cost"] = cost }
            return out
        }
    }

    var folder: URL

    init(folder: URL? = nil) {
        self.folder = folder ?? Paths.support
    }

    var file: URL { folder.appendingPathComponent("autoruns-ended.json") }

    /// The saved entries, newest first. An empty list when the file is missing or broken.
    func entries() -> [Entry] {
        guard let data = try? Data(contentsOf: file),
              let list = try? JSONDecoder.iso.decode([Entry].self, from: data) else { return [] }
        return list
    }

    /// Puts the entry first (an entry with the same id is replaced), keeps the newest `limit`, and saves under the queue lock.
    /// False when it could not save.
    @discardableResult
    func append(_ entry: Entry) -> Bool {
        Items.locked {
            var list = entries().filter { $0.id != entry.id }
            list.insert(entry, at: 0)
            if list.count > Self.limit { list = Array(list.prefix(Self.limit)) }
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try JSONEncoder.pretty.encode(list).write(to: file, options: .atomic)
                return true
            } catch {
                return false
            }
        }
    }
}

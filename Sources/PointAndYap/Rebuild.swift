import Foundation

/// `Pointroo --rebuild <session dir>`: cuts the crops and writes session.md again from the files already in the folder.
/// It never transcribes, never routes, never wakes a session, never touches the queue and never changes a frame.
/// It writes only inside the folder (crops/ and session.md).
enum Rebuild {
    static func run(dir: URL) -> (code: Int32, text: String) {
        guard let data = try? Data(contentsOf: dir.appendingPathComponent("events.json")),
              let events = try? JSONDecoder.iso.decode(SessionEvents.self, from: data) else {
            return (1, "Pointroo: no events.json in \(dir.path)")
        }
        guard let cached = try? Data(contentsOf: dir.appendingPathComponent("transcript.json")),
              let words = try? JSONDecoder().decode([Word].self, from: cached) else {
            return (1, "Pointroo: no transcript.json in \(dir.path)")
        }
        let output = Builder.build(dir: dir, events: events, words: words)
        var text = output.markdown
        let items = Items.sessionItems(dir)
        for (offset, item) in items.enumerated() {
            text += "\nItem \(offset + 1) body:\n\(item.body)\n"
        }
        return (0, text)
    }
}

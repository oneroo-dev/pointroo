import CoreGraphics
import Foundation

/// Which on-screen window is the one the user pointed at: the same app, then the same title.
enum WindowChoice {
    struct Candidate {
        var id: UInt32
        var app: String?
        var bundleID: String?
        var title: String?
        var frame: CGRect
    }

    static func pick(from windows: [Candidate], for point: PointEvent) -> UInt32? {
        let sameApp = windows.filter { window in
            guard window.frame.width >= 100, window.frame.height >= 100 else { return false }
            if let bundle = point.bundleID, !bundle.isEmpty, let mine = window.bundleID { return mine == bundle }
            if let app = point.app, !app.isEmpty { return window.app == app }
            return false
        }
        guard !sameApp.isEmpty else { return nil }
        if let title = point.window, !title.isEmpty {
            if let exact = sameApp.first(where: { $0.title == title }) { return exact.id }
        }
        if sameApp.count == 1 { return sameApp[0].id }
        // Several windows and no title match (a browser tab title changes): the one under the pointed spot, the biggest if several.
        let spot = CGPoint(x: point.at.x, y: point.at.y)
        let under = sameApp.filter { $0.frame.contains(spot) }
        return (under.isEmpty ? nil : under.max { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height })?.id
    }
}

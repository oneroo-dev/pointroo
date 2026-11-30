import CoreGraphics
import Foundation

/// F3, draw on screen: the marks the user draws with Option held while recording. Everything in this file is pure
/// (no windows, no events), so tests cover the geometry, undo, fading, attaching and the item text without any UI.
/// Coordinates are global screen points with the top-left origin, like the rest of the recording.

enum MarkShape: Codable, Equatable {
    case freehand
    case ellipse(Rect)
    case arrow(from: Pt, to: Pt)
}

struct Mark: Codable, Equatable {
    var id: Int
    /// The stroke as the user drew it, in screen coordinates.
    var points: [Pt]
    /// The display the stroke started on (CGDirectDisplayID).
    var screen: UInt32
    /// Seconds since the recording started: when the stroke began and when the mouse button went up.
    var t: Double
    var end: Double
    var shape: MarkShape
    /// The Accessibility element under the circle centre, the arrow tip or the stroke centre. Read after release.
    var element: Element? = nil
}

enum DrawGeometry {
    /// A stroke that ends within this many points of where it began counts as closed.
    static let closeDistance = 40.0
    /// A drag shorter than this is a click, not a mark.
    static let minimumLength = 6.0
    static let minimumPoints = 8
    /// The arrow head and the line width reach this far past the points.
    static let padding = 20.0

    static func distance(_ a: Pt, _ b: Pt) -> Double { hypot(a.x - b.x, a.y - b.y) }

    static func isClosed(start: Pt, end: Pt) -> Bool { distance(start, end) <= closeDistance }

    static func bounds(of points: [Pt]) -> CGRect {
        guard let first = points.first else { return .zero }
        var minX = first.x, maxX = first.x, minY = first.y, maxY = first.y
        for point in points {
            minX = min(minX, point.x); maxX = max(maxX, point.x)
            minY = min(minY, point.y); maxY = max(maxY, point.y)
        }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    static func pathLength(_ points: [Pt]) -> Double {
        var total = 0.0
        if points.count < 2 { return total }
        for index in 1..<points.count { total += distance(points[index - 1], points[index]) }
        return total
    }

    /// With tidy shapes on, the guess; with them off, always the line the user drew.
    static func shape(for points: [Pt], tidy: Bool) -> MarkShape {
        tidy ? guess(points) : .freehand
    }

    /// Closed and round enough gives an ellipse, straight with a small flick at the end gives an arrow, anything else stays freehand.
    static func guess(_ points: [Pt]) -> MarkShape {
        if let round = ellipse(from: points) { return round }
        if let pointer = arrow(from: points) { return pointer }
        return .freehand
    }

    /// The bounding box becomes the ellipse when the stroke is closed, goes round once (about three quarters of a turn or more)
    /// and stays near the ellipse that fits that box.
    static func ellipse(from points: [Pt]) -> MarkShape? {
        guard points.count >= minimumPoints, let first = points.first, let last = points.last,
              isClosed(start: first, end: last) else { return nil }
        let box = bounds(of: points)
        guard box.width >= 24, box.height >= 24 else { return nil }
        let radiusX = box.width / 2, radiusY = box.height / 2
        var sweep = 0.0, radiusSum = 0.0
        var previousAngle: Double?
        for point in points {
            let normalX = (point.x - box.midX) / radiusX, normalY = (point.y - box.midY) / radiusY
            let radius = hypot(normalX, normalY)
            guard radius >= 0.5, radius <= 1.5 else { return nil }
            radiusSum += radius
            let angle = atan2(normalY, normalX)
            if let previous = previousAngle {
                var change = angle - previous
                if change > .pi { change -= 2 * .pi }
                if change < -.pi { change += 2 * .pi }
                sweep += change
            }
            previousAngle = angle
        }
        let mean = radiusSum / Double(points.count)
        guard abs(sweep) >= 1.5 * .pi, mean >= 0.8, mean <= 1.2 else { return nil }
        return .ellipse(Rect(box))
    }

    /// A straight shaft to the point farthest from the start, then a short flick back at the end.
    static func arrow(from points: [Pt]) -> MarkShape? {
        guard points.count >= 5, let start = points.first, let last = points.last else { return nil }
        var tipIndex = 0
        var farthest = 0.0
        for (index, point) in points.enumerated() where distance(start, point) > farthest {
            farthest = distance(start, point)
            tipIndex = index
        }
        let tip = points[tipIndex]
        let shaftLength = farthest
        guard shaftLength >= 40 else { return nil }
        let flickLength = distance(tip, last)
        guard flickLength >= 8, flickLength <= 0.4 * shaftLength, pathLength(Array(points[tipIndex...])) <= 0.6 * shaftLength else { return nil }
        let tolerance = max(6, 0.12 * shaftLength)
        for point in points[0...tipIndex] {
            let cross = abs((tip.x - start.x) * (start.y - point.y) - (start.x - point.x) * (tip.y - start.y)) / shaftLength
            if cross > tolerance { return nil }
        }
        let dot = (tip.x - start.x) * (last.x - tip.x) + (tip.y - start.y) * (last.y - tip.y)
        let cosine = dot / (shaftLength * flickLength)
        guard cosine <= cos(25 * Double.pi / 180) else { return nil }
        return .arrow(from: start, to: tip)
    }
}

extension Mark {
    /// The box of the stroke, plus room for the arrow head and the line width.
    var bounds: CGRect { DrawGeometry.bounds(of: points).insetBy(dx: -DrawGeometry.padding, dy: -DrawGeometry.padding) }

    func overlaps(_ rect: CGRect) -> Bool { bounds.intersects(rect) }

    /// Where to ask Accessibility what was marked: the circle centre, the arrow tip, or the centre of a freehand stroke.
    var probePoint: Pt {
        switch shape {
        case .ellipse(let rect): return Pt(x: rect.cg.midX, y: rect.cg.midY)
        case .arrow(_, let tip): return tip
        case .freehand:
            let box = DrawGeometry.bounds(of: points)
            return Pt(x: box.midX, y: box.midY)
        }
    }
}

/// The marks of one recording. Undo removes the last one, clear throws all away (Escape).
struct MarkSet {
    private(set) var marks: [Mark] = []
    private var nextId = 1

    /// Adds a finished stroke; a click or a tiny drag adds nothing and returns nil.
    mutating func add(points: [Pt], screen: UInt32, start: Double, end: Double, tidy: Bool) -> Mark? {
        guard points.count >= 2, DrawGeometry.pathLength(points) >= DrawGeometry.minimumLength else { return nil }
        let mark = Mark(id: nextId, points: points, screen: screen, t: start, end: max(start, end),
                        shape: DrawGeometry.shape(for: points, tidy: tidy))
        nextId += 1
        marks.append(mark)
        return mark
    }

    /// Removes the last mark, also one that has already faded from the screen.
    @discardableResult
    mutating func undo() -> Mark? { marks.popLast() }

    mutating func clear() { marks.removeAll() }

    mutating func setElement(_ element: Element?, forMark id: Int) {
        guard let index = marks.firstIndex(where: { $0.id == id }) else { return }
        marks[index].element = element
    }
}

/// The overlay fade: a mark is fully shown for 4 s after release, then fades out over 1 s. The saved mark is not touched.
enum DrawFade {
    static let delay = 4.0
    static let duration = 1.0

    static func opacity(secondsSinceRelease seconds: Double) -> Double {
        if seconds <= delay { return 1 }
        if seconds >= delay + duration { return 0 }
        return 1 - (seconds - delay) / duration
    }
}

enum DrawAttach {
    /// The index of the point nearest in time to the mark: the gap between the mark's time span and the point's time span,
    /// the earlier point when two are as near. Nil when the recording has no points.
    static func pointIndex(for mark: Mark, in points: [PointEvent]) -> Int? {
        var bestIndex: Int?
        var bestGap = 0.0
        var bestTime = 0.0
        for point in points {
            let gap = max(point.t - mark.end, mark.t - point.end, 0)
            var better = bestIndex == nil
            if gap < bestGap { better = true }
            if gap == bestGap, point.t < bestTime { better = true }
            if better {
                bestIndex = point.index
                bestGap = gap
                bestTime = point.t
            }
        }
        return bestIndex
    }
}

/// How a mark looks, in the overlay and in the crops: Pointroo gold with a soft dark outline, whatever the app theme is.
enum DrawStyle {
    static let goldRed: Double = 242.0 / 255.0
    static let goldGreen: Double = 193.0 / 255.0
    static let goldBlue: Double = 78.0 / 255.0
    static let lineWidth = 3.0
    static let outlineWidth = 4.0
    static let outlineAlpha = 0.35
    static let headLength = 18.0
    static let headAngle: Double = 28.0 * Double.pi / 180.0

    static var gold: CGColor { CGColor(red: goldRed, green: goldGreen, blue: goldBlue, alpha: 1) }
    static var outline: CGColor { CGColor(red: 0, green: 0, blue: 0, alpha: outlineAlpha) }

    /// The mark as a path in the same coordinates as its points.
    static func path(for mark: Mark) -> CGPath {
        let path = CGMutablePath()
        switch mark.shape {
        case .freehand:
            guard let first = mark.points.first else { return path }
            path.move(to: CGPoint(x: first.x, y: first.y))
            for point in mark.points.dropFirst() { path.addLine(to: CGPoint(x: point.x, y: point.y)) }
        case .ellipse(let rect):
            path.addEllipse(in: rect.cg)
        case .arrow(let from, let tip):
            path.move(to: CGPoint(x: from.x, y: from.y))
            path.addLine(to: CGPoint(x: tip.x, y: tip.y))
            let back = atan2(from.y - tip.y, from.x - tip.x)
            let length = min(headLength, DrawGeometry.distance(from, tip) / 2)
            for side in [-1.0, 1.0] {
                let angle = back + side * headAngle
                path.move(to: CGPoint(x: tip.x, y: tip.y))
                path.addLine(to: CGPoint(x: tip.x + cos(angle) * length, y: tip.y + sin(angle) * length))
            }
        }
        return path
    }

    /// Strokes the marks into a context. `transform` maps screen points to the context; `scale` is image pixels per point.
    static func paint(_ marks: [Mark], in context: CGContext, transform: CGAffineTransform, scale: Double) {
        context.saveGState()
        context.setLineCap(.round)
        context.setLineJoin(.round)
        for mark in marks {
            var move = transform
            guard let moved = path(for: mark).copy(using: &move) else { continue }
            context.addPath(moved)
            context.setStrokeColor(outline)
            context.setLineWidth(outlineWidth * scale)
            context.strokePath()
            context.addPath(moved)
            context.setStrokeColor(gold)
            context.setLineWidth(lineWidth * scale)
            context.strokePath()
        }
        context.restoreGState()
    }
}

/// The one line of item text for a mark.
enum MarkText {
    /// `circled: "Save" button`, `arrow to: "Email" field`, `drawn near: Orders table`. With no words found, `(nothing found)`.
    static func line(for mark: Mark) -> String {
        let words = labelWords(of: mark.element)
        let kind = roleWords(of: mark.element)
        switch mark.shape {
        case .ellipse: return "circled: " + described(words, kind)
        case .arrow: return "arrow to: " + described(words, kind)
        case .freehand: return "drawn near: " + (words ?? "(nothing found)")
        }
    }

    private static func described(_ label: String?, _ role: String?) -> String {
        guard let label else { return role.map { "(\($0) with no name)" } ?? "(nothing found)" }
        return "\"\(label)\"" + (role.map { " " + $0 } ?? "")
    }

    private static func labelWords(of element: Element?) -> String? {
        guard let element else { return nil }
        for candidate in [element.title, element.label, element.value] {
            if let text = candidate?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty { return text }
        }
        return nil
    }

    /// AXButton becomes "button", AXTextField becomes "text field".
    static func roleWords(of element: Element?) -> String? {
        guard var role = element?.role, !role.isEmpty else { return nil }
        if role.hasPrefix("AX") { role.removeFirst(2) }
        var words = ""
        for character in role {
            if character.isUppercase, !words.isEmpty { words += " " }
            words.append(character)
        }
        let result = words.lowercased()
        return result.isEmpty ? nil : result
    }
}

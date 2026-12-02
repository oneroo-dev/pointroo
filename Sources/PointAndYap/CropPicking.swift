import Foundation
import CoreGraphics

/// Which cursor rests get a picture, which rests share one picture, and the box each picture shows.
/// Everything here is pure, so it can be tested without a recording.
enum CropPicking {
    /// A rest shorter than this is cursor travel (clicks are never dropped).
    static let minimumRest = 0.5
    /// A rest this far (in points) from the last kept point is kept even on the same element.
    static let farDistance = 150.0
    /// Kept rests closer than this to every other rest of a run share one picture.
    static let groupDistance = 450.0
    /// Space around the outermost rests of a group in its picture.
    static let groupMargin = 80.0
    static let normalWidth = 900.0
    static let normalHeight = 600.0

    static let picturesNote = "Pictures: one each time the cursor rests or you click; rests close together are shown in one picture."

    /// A point with the number of the sentence it was spoken in.
    struct Candidate {
        var point: PointEvent
        var sentence: Int
    }

    /// The attached points of each sentence, in sentence order, each with its sentence number.
    static func candidates(points: [PointEvent], sentences: [Builder.Sentence]) -> [Candidate] {
        sentences.enumerated().flatMap { offset, sentence in
            sentence.points.map { Candidate(point: points[$0], sentence: offset) }
        }
    }

    static func elementKey(_ point: PointEvent) -> String {
        [point.element?.role, point.element?.title, point.element?.value, point.element?.identifier].map { $0 ?? "" }.joined(separator: "|")
    }

    static func distance(_ first: Pt, _ second: Pt) -> Double {
        hypot(first.x - second.x, first.y - second.y)
    }

    /// The points that get a picture. A click is always kept. A rest shorter than half a second is dropped. Any other rest is kept
    /// when it is the first, or its element differs from the last kept point, or it is 150 points or more from the last kept
    /// point, or it was spoken in another sentence.
    static func pick(_ candidates: [Candidate]) -> [Candidate] {
        var kept: [Candidate] = []
        for candidate in candidates {
            let point = candidate.point
            if point.kind != "click" {
                guard point.end - point.t >= minimumRest else { continue }
                if let last = kept.last {
                    let sameElement = elementKey(last.point) == elementKey(point)
                    let near = distance(last.point.at, point.at) < farDistance
                    if sameElement, near, last.sentence == candidate.sentence { continue }
                }
            }
            kept.append(candidate)
        }
        return kept
    }

    /// The longest pause (seconds) between the end of one rest and the start of the next inside a run.
    static let groupGap = 5.0

    /// Runs of consecutive rests of the whole recording (every rest, short ones too): the same element, each within 450 points of the
    /// run's first rest, no pause over 5 s between one rest's end and the next one's start. Sentences do not split a run.
    /// A click ends a run and is a run of its own.
    static func runs(of points: [PointEvent]) -> [[PointEvent]] {
        var runs: [[PointEvent]] = []
        for point in points {
            if var run = runs.last, point.kind != "click", run[0].kind != "click",
               elementKey(run[0]) == elementKey(point),
               distance(run[0].at, point.at) <= groupDistance,
               point.t - run[run.count - 1].end <= groupGap {
                run.append(point)
                runs[runs.count - 1] = run
            } else {
                runs.append([point])
            }
        }
        return runs
    }

    /// A picture to show: the run it belongs to and the rests of it that picking kept (the marker numbers to list).
    struct Shown {
        var run: [PointEvent]
        var kept: [PointEvent]
    }

    /// The pictures of an item: each run that holds a kept rest, once, in the order of its first kept rest.
    static func shown(kept: [Candidate], runs: [[PointEvent]]) -> [Shown] {
        var runOf: [Int: Int] = [:]
        for (number, run) in runs.enumerated() { for point in run { runOf[point.index] = number } }
        let keptIndexes = Set(kept.map { $0.point.index })
        var done: Set<Int> = []
        var out: [Shown] = []
        for candidate in kept {
            let run = runOf[candidate.point.index].map { runs[$0] } ?? [candidate.point]
            let number = runOf[candidate.point.index] ?? (-1 - candidate.point.index)
            guard done.insert(number).inserted else { continue }
            out.append(Shown(run: run, kept: run.filter { keptIndexes.contains($0.index) }))
        }
        return out
    }

    /// The box for a group of two or more rests: all their positions plus a margin, at least 900 by 600, grown to fit the spread,
    /// at most the display, moved inside the display.
    static func groupRect(positions: [CGPoint], display: CGRect) -> CGRect {
        guard let first = positions.first else { return CGRect(origin: display.origin, size: CGSize(width: min(normalWidth, display.width), height: min(normalHeight, display.height))) }
        var minX = first.x, maxX = first.x, minY = first.y, maxY = first.y
        for position in positions {
            minX = min(minX, position.x); maxX = max(maxX, position.x)
            minY = min(minY, position.y); maxY = max(maxY, position.y)
        }
        let padded = CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY).insetBy(dx: -groupMargin, dy: -groupMargin)
        let width = min(max(padded.width, normalWidth), display.width)
        let height = min(max(padded.height, normalHeight), display.height)
        var rect = CGRect(x: padded.midX - width / 2, y: padded.midY - height / 2, width: width, height: height)
        rect.origin.x = max(display.minX, min(rect.origin.x, display.maxX - width))
        rect.origin.y = max(display.minY, min(rect.origin.y, display.maxY - height))
        return rect
    }

    /// The box for one point. When the element frame is known, fits inside 900 by 600 and holds the point, the box is centred on the
    /// element so the whole element shows. Otherwise it is centred on the cursor.
    static func framedRect(point: CGPoint, elementFrame: CGRect?, display: CGRect) -> CGRect {
        if let frame = elementFrame, frame.width > 0, frame.height > 0,
           frame.width <= normalWidth, frame.height <= normalHeight, frame.contains(point) {
            return Builder.cropRect(center: CGPoint(x: frame.midX, y: frame.midY), display: display)
        }
        return Builder.cropRect(center: point, display: display)
    }

    /// The box of the picture for these points (one point, or a group of rests).
    static func cropBox(for points: [PointEvent], display: CGRect) -> CGRect {
        if points.count > 1 {
            return groupRect(positions: points.map { CGPoint(x: $0.at.x, y: $0.at.y) }, display: display)
        }
        guard let point = points.first else { return Builder.cropRect(center: CGPoint(x: display.midX, y: display.midY), display: display) }
        return framedRect(point: CGPoint(x: point.at.x, y: point.at.y), elementFrame: point.element?.frame?.cg, display: display)
    }

    /// The app under the cursor, from the element path's first entry ("AXApplication 'Dia'"); the frontmost app when there is none.
    static func appName(for point: PointEvent) -> String? {
        if let first = point.element?.path.first, let name = applicationName(fromPathEntry: first) { return name }
        return point.app
    }

    static func applicationName(fromPathEntry entry: String) -> String? {
        let prefix = "AXApplication '"
        guard entry.hasPrefix(prefix), entry.hasSuffix("'"), entry.count > prefix.count else { return nil }
        let name = String(entry.dropFirst(prefix.count).dropLast())
        return name.isEmpty ? nil : name
    }

    /// Marker numbers of a group: "[3]-[7]" when they run in order, else "[3], [5], [8]".
    static func markerText(_ numbers: [Int]) -> String {
        guard let first = numbers.first, let last = numbers.last else { return "" }
        if numbers.count > 1, numbers.enumerated().allSatisfy({ $0.element == first + $0.offset }) { return "[\(first)]-[\(last)]" }
        return numbers.map { "[\($0)]" }.joined(separator: ", ")
    }

    /// "(1487, 973), (1337, 955)": where each rest of a group was.
    static func positionsText(_ group: [PointEvent]) -> String {
        group.map { "(\(Int($0.at.x)), \(Int($0.at.y)))" }.joined(separator: ", ")
    }
}

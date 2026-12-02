import AppKit
import Foundation

/// Turns a recorded session (events.json, frames, words) into crops and session.md, without a model.
enum Builder {
    struct Sentence { var words: [Word]; var start: Double; var end: Double; var points: [Int] }

    static func sentences(_ words: [Word]) -> [Sentence] {
        var out: [Sentence] = []
        var cur: [Word] = []
        for w in words {
            if let last = cur.last, w.start - last.end > 0.7 {
                out.append(Sentence(words: cur, start: cur[0].start, end: last.end, points: [])); cur = []
            }
            cur.append(w)
            if let c = w.text.last, ".?!".contains(c) {
                out.append(Sentence(words: cur, start: cur[0].start, end: w.end, points: [])); cur = []
            }
        }
        if let last = cur.last { out.append(Sentence(words: cur, start: cur[0].start, end: last.end, points: [])) }
        return out
    }

    /// Each point joins the sentence it overlaps most (0.5 s slack), else the nearest within 1.5 s; clicks always join one.
    static func attach(_ points: [PointEvent], to sentences: inout [Sentence]) -> [Int] {
        var loose: [Int] = []
        for p in points {
            var best: (i: Int, score: Double)?
            for (i, s) in sentences.enumerated() {
                let overlap = min(p.end, s.end + 0.5) - max(p.t, s.start - 0.5)
                let gap = max(s.start - p.end, p.t - s.end, 0)
                let score = overlap > 0 ? overlap : -gap
                if best == nil || score > best!.score { best = (i, score) }
            }
            if let b = best, b.score > -1.5 || p.kind == "click" { sentences[b.i].points.append(p.index) } else { loose.append(p.index) }
        }
        return loose
    }

    /// The sentence text with [n] markers after the word spoken closest to each point's start.
    static func marked(_ s: Sentence, _ points: [PointEvent]) -> String {
        var after: [Int: [Int]] = [:]
        for idx in s.points {
            let p = points[idx]
            let wi = s.words.enumerated().min { abs($0.element.start - p.t) < abs($1.element.start - p.t) }?.offset ?? 0
            after[wi, default: []].append(idx + 1)
        }
        return s.words.enumerated().map { i, w in
            w.text + (after[i].map { " " + $0.map { "[\($0)]" }.joined() } ?? "")
        }.joined(separator: " ")
    }

    // MARK: Crops

    /// The crop box around a point: 900 by 600 points (less on a small display), moved inside the display.
    static func cropRect(center: CGPoint, display d: CGRect) -> CGRect {
        let cw = min(900.0, d.width), ch = min(600.0, d.height)
        var r = CGRect(x: center.x - cw / 2, y: center.y - ch / 2, width: cw, height: ch)
        r.origin.x = max(d.minX, min(r.origin.x, d.maxX - cw))
        r.origin.y = max(d.minY, min(r.origin.y, d.maxY - ch))
        return r
    }

    /// The crop box for a mark that no crop of its point shows: the mark with a margin, at least 320 by 200, at most 900 by 600.
    static func markCropRect(around bounds: CGRect, display d: CGRect) -> CGRect {
        let padded = bounds.insetBy(dx: -markMargin, dy: -markMargin)
        let cw = min(max(padded.width, 320), 900, d.width), ch = min(max(padded.height, 200), 600, d.height)
        var r = CGRect(x: padded.midX - cw / 2, y: padded.midY - ch / 2, width: cw, height: ch)
        r.origin.x = max(d.minX, min(r.origin.x, d.maxX - cw))
        r.origin.y = max(d.minY, min(r.origin.y, d.maxY - ch))
        return r
    }

    static let markMargin = 80.0

    /// The cursor ring drawn on a crop: thin and see-through, so the text under it stays readable.
    static let ringRadius = 12.0
    static let ringLineWidth = 1.5
    static let ringAlpha = 0.6
    static let ringDotSize = 3.0
    static let ringDotAlpha = 0.8

    /// With `marks` (the ones drawn near this point), each is painted on top of the cut in gold with its outline.
    static func crop(_ p: PointEvent, frames: [Frame], dir: URL, marks: [Mark] = []) -> String? {
        crop(group: [p], frames: frames, dir: dir, marks: marks)
    }

    /// One crop for a run of rests (or one point): the frame and the file name come from the first point, a cursor ring is drawn for each.
    static func crop(group: [PointEvent], frames: [Frame], dir: URL, marks: [Mark] = []) -> String? {
        guard let p = group.first, let name = p.frame, let f = frames.first(where: { $0.file == name }) else { return nil }
        let r = CropPicking.cropBox(for: group, display: f.display.cg)
        return render(frame: f, rect: r, file: String(format: "crops/%02d.jpg", p.index + 1), dir: dir, points: group, marks: marks)
    }

    /// A crop around a mark that none of its point's crops shows. No cursor ring, only the mark.
    static func crop(_ mark: Mark, frame f: Frame, dir: URL) -> String? {
        let r = markCropRect(around: mark.bounds, display: f.display.cg)
        return render(frame: f, rect: r, file: String(format: "crops/mark-%02d.jpg", mark.id), dir: dir, points: [], marks: [mark])
    }

    private static func render(frame f: Frame, rect r: CGRect, file: String, dir: URL, points: [PointEvent], marks: [Mark]) -> String? {
        guard let img = NSImage(contentsOf: dir.appendingPathComponent(f.file))?.cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { return nil }
        let d = f.display.cg, s = f.scale
        let cw = r.width, ch = r.height
        let px = CGRect(x: (r.minX - d.minX) * s, y: (r.minY - d.minY) * s, width: cw * s, height: ch * s)
        guard let cut = img.cropping(to: px) else { return nil }

        let outW = min(1200.0, cut.width.d), k = outW / cut.width.d, outH = cut.height.d * k
        guard let ctx = CGContext(data: nil, width: Int(outW), height: Int(outH), bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        ctx.draw(cut, in: CGRect(x: 0, y: 0, width: outW, height: outH))
        // Points to image space (CGContext has a bottom-left origin).
        let toImg = { (x: Double, y: Double) in CGPoint(x: (x - r.minX) * s * k, y: outH - (y - r.minY) * s * k) }
        if !points.isEmpty {
            let elementFrames = points.compactMap { $0.element?.frame }
            if elementFrames.count == points.count, elementFrames.allSatisfy({ $0 == elementFrames[0] }) {
                let ef = elementFrames[0].cg
                if ef.width < cw * 0.9 || ef.height < ch * 0.9 {
                    let a = toImg(ef.minX, ef.maxY), b = toImg(ef.maxX, ef.minY)
                    ctx.setStrokeColor(NSColor.systemYellow.withAlphaComponent(0.9).cgColor)
                    ctx.setLineWidth(2 * s * k)
                    ctx.stroke(CGRect(x: a.x, y: a.y, width: b.x - a.x, height: b.y - a.y))
                }
            }
            for p in points {
                let c = toImg(p.at.x, p.at.y), rad = ringRadius * s * k
                ctx.setStrokeColor(NSColor.systemRed.withAlphaComponent(ringAlpha).cgColor)
                ctx.setLineWidth(ringLineWidth * s * k)
                ctx.strokeEllipse(in: CGRect(x: c.x - rad, y: c.y - rad, width: rad * 2, height: rad * 2))
                ctx.setFillColor(NSColor.systemRed.withAlphaComponent(ringDotAlpha).cgColor)
                let dot = ringDotSize * s * k
                ctx.fillEllipse(in: CGRect(x: c.x - dot / 2, y: c.y - dot / 2, width: dot, height: dot))
            }
        }
        let shown = marks.filter { $0.overlaps(r) }
        if !shown.isEmpty {
            let toImage = CGAffineTransform(a: s * k, b: 0, c: 0, d: -s * k, tx: -r.minX * s * k, ty: outH + r.minY * s * k)
            DrawStyle.paint(shown, in: ctx, transform: toImage, scale: s * k)
        }
        guard let out = ctx.makeImage() else { return nil }
        return Screen.write(out, to: dir.appendingPathComponent(file), quality: 0.8) ? file : nil
    }

    // MARK: session.md

    static func describe(_ p: PointEvent) -> String {
        var parts: [String] = []
        if let e = p.element {
            var what = e.role ?? "element"
            if let sub = e.subrole { what += "/\(sub)" }
            let name = e.title ?? e.label ?? e.value
            if let name { what += " \"\(name)\"" }
            parts.append(what)
            if let v = e.value, v != name { parts.append("value \"\(v)\"") }
            if let h = e.help { parts.append("help \"\(h)\"") }
            if let id = e.identifier { parts.append("identifier `\(id)`") }
        } else {
            parts.append("no Accessibility element")
        }
        return parts.joined(separator: ", ")
    }

    struct Output { var markdown: String; var crops: [Int: String]; var attached: [Int]; var markCrops: [Int: String] = [:] }

    /// The marks drawn near each point (point index to marks): a mark belongs to the point nearest in time.
    /// Marks of a recording with no points belong to nobody and are not here.
    static func marksByPoint(_ marks: [Mark], points: [PointEvent]) -> [Int: [Mark]] {
        var out: [Int: [Mark]] = [:]
        for mark in marks { if let index = DrawAttach.pointIndex(for: mark, in: points) { out[index, default: []].append(mark) } }
        return out
    }

    /// The screenshot to cut a lone mark from: the frame of its own point when that frame shows the mark's display,
    /// else the frame nearest in time on that display.
    static func frame(for mark: Mark, points: [PointEvent], frames: [Frame]) -> Frame? {
        guard let start = mark.points.first else { return nil }
        let spot = CGPoint(x: start.x, y: start.y)
        let shown = frames.filter { $0.display.cg.contains(spot) }
        if let index = DrawAttach.pointIndex(for: mark, in: points), let name = points.first(where: { $0.index == index })?.frame,
           let own = shown.first(where: { $0.file == name }) { return own }
        return shown.min { abs($0.t - mark.t) < abs($1.t - mark.t) }
    }

    /// True when the crop of the mark's point (if it has one) shows the mark.
    static func isShown(_ mark: Mark, in crop: (point: PointEvent, frame: Frame)?) -> Bool {
        guard let crop else { return false }
        return mark.overlaps(CropPicking.cropBox(for: [crop.point], display: crop.frame.display.cg))
    }

    /// The marks that no crop of their point shows, each with the frame to cut its own crop from.
    /// `groupRects` holds the box of the shared crop for each point that is part of a group (point index to box).
    static func lonelyMarks(_ marks: [Mark], events: SessionEvents, crops: [Int: String],
                            groupRects: [Int: CGRect] = [:]) -> [(mark: Mark, frame: Frame)] {
        var out: [(mark: Mark, frame: Frame)] = []
        for mark in marks {
            var own: (point: PointEvent, frame: Frame)?
            if let owner = DrawAttach.pointIndex(for: mark, in: events.points), crops[owner] != nil,
               let name = events.points[owner].frame, let shownFrame = events.frames.first(where: { $0.file == name }) {
                own = (events.points[owner], shownFrame)
                if let rect = groupRects[owner], mark.overlaps(rect) { continue }
            }
            if isShown(mark, in: own) { continue }
            if let source = Builder.frame(for: mark, points: events.points, frames: events.frames) { out.append((mark, source)) }
        }
        return out
    }

    static func build(dir: URL, events: SessionEvents, words: [Word]) -> Output {
        try? FileManager.default.createDirectory(at: dir.appendingPathComponent("crops"), withIntermediateDirectories: true)
        var sents = sentences(words)
        let loose = attach(events.points, to: &sents)
        var crops: [Int: String] = [:]
        let attached = sents.flatMap(\.points)
        let marks = events.marks ?? []
        let owned = marksByPoint(marks, points: events.points)
        let attachedSet = Set(attached)
        let keptIndexes = Set(CropPicking.pick(CropPicking.candidates(points: events.points, sentences: sents)).map { $0.point.index })
        let runs = CropPicking.runs(of: events.points).filter { run in run.count > 1 && run.contains { attachedSet.contains($0.index) } }
        var groupOf: [Int: [PointEvent]] = [:]
        for run in runs { for member in run { groupOf[member.index] = run } }
        var groupRects: [Int: CGRect] = [:]
        for i in attached where groupOf[i] == nil {
            if let c = crop(events.points[i], frames: events.frames, dir: dir, marks: owned[i] ?? []) { crops[i] = c }
        }
        for run in runs {
            let runMarks = run.flatMap { owned[$0.index] ?? [] }
            guard let c = crop(group: run, frames: events.frames, dir: dir, marks: runMarks) else { continue }
            let display = run[0].frame.flatMap { name in events.frames.first(where: { $0.file == name }) }?.display.cg
            let box = display.map { CropPicking.cropBox(for: run, display: $0) }
            for member in run {
                crops[member.index] = c
                if let box { groupRects[member.index] = box }
            }
        }
        var markCrops: [Int: String] = [:]
        for lonely in lonelyMarks(marks, events: events, crops: crops, groupRects: groupRects) {
            if let c = crop(lonely.mark, frame: lonely.frame, dir: dir) { markCrops[lonely.mark.id] = c }
        }

        let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd HH:mm"
        let apps = Array(Set(events.points.compactMap { p in
            CropPicking.appName(for: p).map { $0 == p.app ? "\($0) (\(p.bundleID ?? "?"))" : $0 }
        })).sorted()
        var md = "# Pointroo session \(df.string(from: events.started)) (\(Int(events.duration)) s)\n\n"
        md += "Folder: `\(dir.path)`\n"
        if !apps.isEmpty { md += "Apps pointed at: \(apps.joined(separator: ", "))\n" }
        md += "\nMarkers like [3] show where the cursor rested or clicked while that word was spoken. Coordinates are screen "
        md += "points from the top left of the main display. Crops: red ring is the cursor, yellow box is the element's frame.\n"
        md += "\n\(CropPicking.picturesNote)\n"

        md += "\n## Timeline\n"
        var listedRuns: Set<Int> = []
        for s in sents {
            md += "\n**[\(clock(s.start))] \"\(marked(s, events.points))\"**\n"
            for i in s.points {
                let p = events.points[i]
                if let run = groupOf[i] {
                    guard listedRuns.insert(run[0].index).inserted else { continue }
                    let keptMembers = run.filter { keptIndexes.contains($0.index) }
                    let numbered = keptMembers.isEmpty ? run.filter { attachedSet.contains($0.index) } : keptMembers
                    let p = run[0]
                    var line = "- \(CropPicking.markerText(numbered.map { $0.index + 1 })) rested around (\(Int(p.at.x)), \(Int(p.at.y))), \(clock(p.t))"
                    if let a = CropPicking.appName(for: p) { line += " in \(a)" }
                    if let w = p.window { line += ", window \"\(w)\"" }
                    if let u = p.url { line += ", \(u)" }
                    line += ": \(describe(p))"
                    md += line + "\n"
                    md += "  - rests at: \(CropPicking.positionsText(run))\n"
                    if let path = p.element?.path, !path.isEmpty { md += "  - inside: \(path.suffix(6).joined(separator: " > "))\n" }
                    if let c = crops[i] { md += "  - crop: `\(dir.appendingPathComponent(c).path)`\n" }
                    continue
                }
                var line = "- [\(i + 1)] \(p.kind) at (\(Int(p.at.x)), \(Int(p.at.y))), \(clock(p.t))"
                if let a = CropPicking.appName(for: p) { line += " in \(a)" }
                if let w = p.window { line += ", window \"\(w)\"" }
                if let u = p.url { line += ", \(u)" }
                line += ": \(describe(p))"
                md += line + "\n"
                if let path = p.element?.path, !path.isEmpty { md += "  - inside: \(path.suffix(6).joined(separator: " > "))\n" }
                if let c = crops[i] { md += "  - crop: `\(dir.appendingPathComponent(c).path)`\n" }
            }
        }
        if words.isEmpty { md += "\n(No speech recognised.)\n" }
        if !loose.isEmpty {
            md += "\n## Points made while silent (probably cursor travel)\n\n"
            for i in loose {
                let p = events.points[i]
                md += "- [\(i + 1)] \(clock(p.t)) in \(CropPicking.appName(for: p) ?? "?"): \(describe(p))\n"
            }
        }
        if !marks.isEmpty {
            md += "\n## Drawn on screen\n\nThe user drew these with Option held. Gold lines in the crops are the same marks.\n\n"
            for mark in marks {
                var line = "- \(clock(mark.t)): \(MarkText.line(for: mark))"
                if let index = DrawAttach.pointIndex(for: mark, in: events.points) { line += " (near [\(index + 1)])" }
                if let c = markCrops[mark.id] { line += ", crop: `\(dir.appendingPathComponent(c).path)`" }
                md += line + "\n"
            }
        }
        md += "\n## Transcript\n\n" + words.map(\.text).joined(separator: " ") + "\n"
        try? md.write(to: dir.appendingPathComponent("session.md"), atomically: true, encoding: .utf8)
        return Output(markdown: md, crops: crops, attached: attached, markCrops: markCrops)
    }

    static func clock(_ t: Double) -> String { String(format: "%02d:%02d", Int(t) / 60, Int(t) % 60) }
}

private extension Int { var d: Double { Double(self) } }

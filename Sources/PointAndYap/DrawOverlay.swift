import AppKit
import ApplicationServices
import QuartzCore

/// F3, draw on screen: the overlay windows, the Option key and the controller. The logic (shapes, undo, fade, attach) is in
/// DrawMarks.swift and is tested without any UI; this file only turns the mouse and keys into calls to it.

/// A borderless panel that never takes the app to the front and never becomes the key window.
final class DrawPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// One screen's canvas. Marks are CAShapeLayers (a dark outline under a gold line); a mark fades with a Core Animation
/// opacity animation that starts 4 s after release, and its layers are dropped once it is gone.
final class DrawCanvasView: NSView {
    /// The screen's top-left corner in global top-left coordinates.
    let topLeft: CGPoint
    let displayID: UInt32
    var onStrokeBegan: (() -> Void)?
    var onStrokeEnded: (([Pt], UInt32) -> Void)?

    private var current: [Pt] = []
    private let live = DrawCanvasView.layers()
    private var layersByMark: [Int: [CAShapeLayer]] = [:]

    init(screen: NSScreen) {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? screen.frame.height
        topLeft = CGPoint(x: screen.frame.minX, y: primaryHeight - screen.frame.maxY)
        displayID = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
        super.init(frame: NSRect(origin: .zero, size: screen.frame.size))
        wantsLayer = true
        for shape in live { layer?.addSublayer(shape) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private static func layers() -> [CAShapeLayer] {
        let outline = shapeLayer(color: DrawStyle.outline, width: DrawStyle.outlineWidth)
        let gold = shapeLayer(color: DrawStyle.gold, width: DrawStyle.lineWidth)
        return [outline, gold]
    }

    private static func shapeLayer(color: CGColor, width: Double) -> CAShapeLayer {
        let shape = CAShapeLayer()
        shape.fillColor = nil
        shape.strokeColor = color
        shape.lineWidth = CGFloat(width)
        shape.lineCap = .round
        shape.lineJoin = .round
        return shape
    }

    /// Global top-left points to this layer's bottom-left coordinates.
    private var toLayer: CGAffineTransform {
        CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: -topLeft.x, ty: bounds.height + topLeft.y)
    }

    private func point(_ event: NSEvent) -> Pt {
        let local = event.locationInWindow
        return Pt(x: topLeft.x + local.x, y: topLeft.y + bounds.height - local.y)
    }

    private func showLive() {
        let path = DrawStyle.path(for: Mark(id: 0, points: current, screen: displayID, t: 0, end: 0, shape: .freehand))
        var move = toLayer
        let moved = path.copy(using: &move)
        live.forEach { $0.path = moved }
    }

    override func mouseDown(with event: NSEvent) {
        current = [point(event)]
        onStrokeBegan?()
        showLive()
    }

    override func mouseDragged(with event: NSEvent) {
        current.append(point(event))
        showLive()
    }

    override func mouseUp(with event: NSEvent) {
        current.append(point(event))
        let points = current
        current = []
        live.forEach { $0.path = nil }
        onStrokeEnded?(points, displayID)
    }

    /// Draws a finished mark (if it starts on this screen), with its fade.
    func show(_ mark: Mark) {
        guard let root = layer, layersByMark[mark.id] == nil else { return }
        var move = toLayer
        guard let moved = DrawStyle.path(for: mark).copy(using: &move) else { return }
        let shapes = DrawCanvasView.layers()
        for shape in shapes {
            shape.path = moved
            root.addSublayer(shape)
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 1
            fade.toValue = 0
            fade.beginTime = shape.convertTime(CACurrentMediaTime(), from: nil) + DrawFade.delay
            fade.duration = DrawFade.duration
            fade.fillMode = .both
            fade.isRemovedOnCompletion = false
            shape.add(fade, forKey: "fade")
        }
        layersByMark[mark.id] = shapes
        let id = mark.id
        DispatchQueue.main.asyncAfter(deadline: .now() + DrawFade.delay + DrawFade.duration + 0.2) { [weak self] in self?.remove(markID: id) }
    }

    func remove(markID id: Int) {
        layersByMark.removeValue(forKey: id)?.forEach { $0.removeFromSuperlayer() }
    }
}

/// Swallows Option+Z while it runs, so the app under it does not type a character. A key tap that changes events needs only the
/// Accessibility permission Pointroo already has. When the tap cannot be made, a plain global monitor still calls undo (the key
/// then also reaches the app underneath).
final class DrawUndoKey {
    /// Called on the main queue.
    let onUndo: () -> Void
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var monitor: Any?

    /// Option+Z alone: the Z key (key code 6) with Option, and without Command or Control.
    static func isUndo(keyCode: Int, flags: CGEventFlags) -> Bool {
        if keyCode != 6 { return false }
        if !flags.contains(.maskAlternate) { return false }
        if flags.contains(.maskCommand) { return false }
        return !flags.contains(.maskControl)
    }

    init(onUndo: @escaping () -> Void) {
        self.onUndo = onUndo
        let mask: CGEventMask = 1 << CGEventMask(CGEventType.keyDown.rawValue)
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
                                callback: drawUndoTapCallback, userInfo: refcon)
        if let tap {
            source = CFMachPortCreateRunLoopSource(nil, tap, 0)
            if let source { CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes) }
            CGEvent.tapEnable(tap: tap, enable: true)
        } else {
            monitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
                let flags = CGEventFlags(rawValue: UInt64(event.modifierFlags.rawValue))
                if Self.isUndo(keyCode: Int(event.keyCode), flags: flags) { self?.requestUndo() }
            }
        }
    }

    /// Runs the undo on the main queue, never inside the tap callback.
    func requestUndo() {
        let undo = onUndo
        DispatchQueue.main.async { undo() }
    }

    /// The system switched the tap off (too slow, or by user input): turn it on again.
    func reenable() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
    }

    func stop() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let monitor { NSEvent.removeMonitor(monitor) }
        source = nil
        tap = nil
        monitor = nil
    }
}

/// The event tap callback: a plain top-level function that captures nothing. It only reads the event, asks the DrawUndoKey in the
/// refcon to act on the main queue, and says whether the event is swallowed (Option+Z) or passed on.
private func drawUndoTapCallback(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent,
                                 refcon: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    guard let refcon else { return Unmanaged.passUnretained(event) }
    let key = Unmanaged<DrawUndoKey>.fromOpaque(refcon).takeUnretainedValue()
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        key.reenable()
        return Unmanaged.passUnretained(event)
    }
    if type != .keyDown { return Unmanaged.passUnretained(event) }
    let keyCode = Int(event.getIntegerValueField(.keyboardEventKeycode))
    if !DrawUndoKey.isUndo(keyCode: keyCode, flags: event.flags) { return Unmanaged.passUnretained(event) }
    key.requestUndo()
    return nil
}

/// Where an overlay panel sits: a display, its frame, and the primary display's height (the top-left origin depends on it).
/// A screen that is plugged in, unplugged or moved changes the list of these.
struct ScreenPlacement: Equatable {
    var displayID: UInt32
    var frame: CGRect
    var primaryHeight: CGFloat

    /// Which current panels no longer match a screen (remove, highest index first) and which wanted screens have no panel (add).
    static func changes(current: [ScreenPlacement], wanted: [ScreenPlacement]) -> (remove: [Int], add: [Int]) {
        var remove: [Int] = []
        for index in current.indices.reversed() where !wanted.contains(current[index]) { remove.append(index) }
        var add: [Int] = []
        for index in wanted.indices where !current.contains(wanted[index]) { add.append(index) }
        return (remove, add)
    }
}

/// Runs the drawing for one recording: an overlay per screen, Option to draw, Option+Z to undo. Made when a recording starts;
/// `finish` (Stop) clears the overlay at once and keeps the marks for the item, `cancel` (Escape) throws them away.
@MainActor
final class DrawController {
    private var markSet = MarkSet()
    private var panels: [NSPanel] = []
    private var canvases: [DrawCanvasView] = []
    /// Where each panel was put, in the same order as `panels` and `canvases`.
    private var placements: [ScreenPlacement] = []
    private var screenObserver: Any?
    private var monitors: [Any] = []
    private var undoKey: DrawUndoKey?
    private var stroking = false
    private var strokeStart = 0.0
    private var pendingReads = 0
    private(set) var isRunning = false
    /// True while Option is held: the overlay takes the mouse and the pill says "Drawing".
    private(set) var optionDown = false

    private let now: () -> Double
    private let tidy: () -> Bool
    private let readElement: (Pt) -> Element?
    /// Called with true when Option goes down and false when it comes up (the pill shows "Drawing - let go to keep").
    var onDrawingChanged: ((Bool) -> Void)?

    var marks: [Mark] { markSet.marks }

    /// `now` is the seconds since the recording started; `tidy` says whether round strokes and arrows are cleaned up;
    /// `readElement` reads the Accessibility element at a point (it runs off the main thread).
    init(now: @escaping () -> Double, tidy: @escaping () -> Bool, readElement: @escaping (Pt) -> Element?) {
        self.now = now
        self.tidy = tidy
        self.readElement = readElement
    }

    /// The real Accessibility read: the element under the point, skipping Pointroo's own overlay.
    nonisolated static func elementUnderOverlay(_ spot: Pt) -> Element? {
        AXProbe.elementIgnoringOwnWindows(at: CGPoint(x: spot.x, y: spot.y))
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        for screen in NSScreen.screens { addPanel(for: screen) }
        screenObserver = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil,
                                                                queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.syncScreens() }
        }
        let changed: (NSEvent) -> Void = { [weak self] event in
            let flags = event.modifierFlags
            MainActor.assumeIsolated { self?.setOption(flags.contains(.option) && !flags.contains(.command)) }
        }
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged, handler: changed) { monitors.append(monitor) }
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged, handler: { changed($0); return $0 }) { monitors.append(monitor) }
        undoKey = DrawUndoKey { [weak self] in MainActor.assumeIsolated { self?.undo() } }
        let flags = NSEvent.modifierFlags
        setOption(flags.contains(.option) && !flags.contains(.command))
    }

    private func addPanel(for screen: NSScreen) {
        let canvas = DrawCanvasView(screen: screen)
        canvas.onStrokeBegan = { [weak self] in
            guard let self else { return }
            stroking = true
            strokeStart = now()
        }
        canvas.onStrokeEnded = { [weak self] points, display in self?.strokeEnded(points, display: display) }
        let panel = DrawPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue - 1)   // under the pill
        panel.isFloatingPanel = true
        panel.hasShadow = false
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.sharingType = .none                  // never in a screenshot: the marks are burned in once, by our own code
        panel.ignoresMouseEvents = true            // click-through, except while Option is held
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.contentView = canvas
        panel.setFrame(screen.frame, display: false)
        panel.orderFrontRegardless()
        panels.append(panel)
        canvases.append(canvas)
        placements.append(Self.placement(of: screen))
    }

    private static func placement(of screen: NSScreen) -> ScreenPlacement {
        let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
        return ScreenPlacement(displayID: id, frame: screen.frame, primaryHeight: NSScreen.screens.first?.frame.height ?? screen.frame.height)
    }

    /// A screen was plugged in, unplugged or moved: panels for screens that stay are kept (with their marks on them),
    /// panels for screens that went are closed, and screens that are new get a panel. The saved marks are never touched.
    private func syncScreens() {
        guard isRunning else { return }
        let screens = NSScreen.screens
        let changes = ScreenPlacement.changes(current: placements, wanted: screens.map { Self.placement(of: $0) })
        for index in changes.remove {
            panels[index].orderOut(nil)
            panels[index].contentView = nil
            panels[index].close()
            panels.remove(at: index)
            canvases.remove(at: index)
            placements.remove(at: index)
            stroking = false
        }
        for index in changes.add { addPanel(for: screens[index]) }
        updateMouse()
    }

    private func setOption(_ down: Bool) {
        guard isRunning else { return }
        let changed = down != optionDown
        optionDown = down
        updateMouse()
        if changed { onDrawingChanged?(down) }
    }

    /// The overlay takes the mouse while Option is held, and until a stroke that began with Option ends.
    private func updateMouse() {
        let takes = optionDown || stroking
        panels.forEach { $0.ignoresMouseEvents = !takes }
    }

    private func strokeEnded(_ points: [Pt], display: UInt32) {
        stroking = false
        updateMouse()
        guard let mark = markSet.add(points: points, screen: display, start: strokeStart, end: now(), tidy: tidy()) else { return }
        canvases.forEach { canvas in
            if canvas.displayID == display { canvas.show(mark) }
        }
        let spot = mark.probePoint
        let read = readElement
        pendingReads += 1
        let markID = mark.id
        DispatchQueue.global(qos: .userInitiated).async {
            let element = read(spot)
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated { self?.finishRead(element, markID: markID) }
            }
        }
    }

    private func finishRead(_ element: Element?, markID: Int) {
        markSet.setElement(element, forMark: markID)
        pendingReads -= 1
    }

    /// Option+Z: removes the last mark, also one that has faded from the screen.
    func undo() {
        guard isRunning, let mark = markSet.undo() else { return }
        canvases.forEach { $0.remove(markID: mark.id) }
    }

    private func tearDown() {
        guard isRunning else { return }
        isRunning = false
        monitors.forEach { NSEvent.removeMonitor($0) }
        monitors = []
        undoKey?.stop()
        undoKey = nil
        panels.forEach { $0.orderOut(nil); $0.contentView = nil; $0.close() }
        panels = []
        canvases = []
        placements = []
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
        screenObserver = nil
        stroking = false
        if optionDown { optionDown = false; onDrawingChanged?(false) }
    }

    /// Stop: the overlay goes at once. The marks stay for `marksWhenRead`.
    func finish() { tearDown() }

    /// Escape: the overlay goes at once and every mark is thrown away.
    func cancel() {
        markSet.clear()
        tearDown()
    }

    /// The marks, after the Accessibility reads that were still running have ended (at most about a second).
    func marksWhenRead() async -> [Mark] {
        for _ in 0..<20 where pendingReads > 0 { try? await Task.sleep(nanoseconds: 50_000_000) }
        return markSet.marks
    }
}

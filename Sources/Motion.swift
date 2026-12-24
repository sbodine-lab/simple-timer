import AppKit

/// A value on a spring that settles without overshooting. It keeps its speed when sent somewhere new halfway,
/// so clicking quickly never makes anything jump.
struct Spring {
    var x: CGFloat, v: CGFloat = 0, to: CGFloat
    /// Higher is quicker. At 20, nine tenths of the way takes about a fifth of a second.
    var pull: CGFloat = 20

    init(_ x: CGFloat, to: CGFloat? = nil, pull: CGFloat = 20) { self.x = x; self.to = to ?? x; self.pull = pull }
    mutating func step(_ dt: CGFloat) { // exact for any length of step, so a late frame only skips ahead
        let a = x - to, b = v + pull * a, e = exp(-pull * dt)
        x = to + (a + b * dt) * e
        v = (b - pull * (a + b * dt)) * e
    }
    /// Too close to the end to see: a quarter of a point, or for a fade less than one shade.
    func rests(_ near: CGFloat = 0.25) -> Bool { abs(x - to) < near && abs(v) < near * 40 }
    mutating func settle() { x = to; v = 0 }
}

/// One page of the window. While it leaves it can be seen but not used.
final class Sheet: NSView {
    var leaving = false { didSet { setAccessibilityHidden(leaving) } }
    var shift = Spring(0), alpha = Spring(1)

    init(_ content: NSView, size: NSSize) {
        super.init(frame: NSRect(origin: .zero, size: size))
        wantsLayer = true
        content.translatesAutoresizingMaskIntoConstraints = false
        addSubview(content)
        NSLayoutConstraint.activate([content.topAnchor.constraint(equalTo: topAnchor), content.leadingAnchor.constraint(equalTo: leadingAnchor)])
    }
    required init?(coder: NSCoder) { fatalError() }
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { leaving ? nil : super.hitTest(point) }
    override func performKeyEquivalent(with event: NSEvent) -> Bool { leaving ? false : super.performKeyEquivalent(with: event) }
    func place() {
        // Only the layer moves, so nothing on the page is drawn or laid out again.
        layer?.setAffineTransform(CGAffineTransform(translationX: shift.x, y: 0))
        layer?.opacity = Float(max(0, min(1, alpha.x)))
    }
}

/// The inside of a window whose pages slide and fade while its height and the pill behind the chosen tab follow,
/// all on one clock, once per screen refresh. Nothing runs when nothing moves.
final class Stage: NSView {
    /// Off in the picture tests, which want every page at rest.
    static var moves = true
    static let distance: CGFloat = 44

    private(set) var sheet: Sheet?
    private var old: [Sheet] = []
    private var tabs: [TextTab] = []
    private let pill = Lozenge(), track = Track()
    private var pillX = Spring(0), pillWide = Spring(0), pillAlpha = Spring(0), tall = Spring(0)
    private var link: CADisplayLink?
    private var last: CFTimeInterval?

    init(tabs: [TextTab], gear: NSView, width: CGFloat) {
        self.tabs = tabs
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: 100))
        wantsLayer = true
        addSubview(track); addSubview(pill)
        let gap: CGFloat = 2
        var x = ((width - tabs.reduce(-gap) { $0 + $1.fittingSize.width + gap }) / 2).rounded()
        for t in tabs {
            t.frame = NSRect(origin: NSPoint(x: x, y: 10), size: t.fittingSize)
            addSubview(t)
            x += t.frame.width + gap
        }
        if let a = tabs.first, let b = tabs.last { track.frame = a.frame.union(b.frame).insetBy(dx: -3, dy: -3) }
        gear.frame = NSRect(x: width - 38, y: 11, width: 26, height: 26)
        addSubview(gear)
    }
    required init?(coder: NSCoder) { fatalError() }
    override var isFlipped: Bool { true }

    /// `side` is where the new page comes from: 1 right, -1 left, 0 for the same page with something changed on it.
    func show(_ content: NSView, size: NSSize, tab: Int?, from side: CGFloat) {
        guard let window else { return }
        let moves = Self.moves && window.isVisible && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let next = Sheet(content, size: size)
        if let sheet {
            if side != 0, moves {
                sheet.leaving = true
                sheet.shift.to = -side * Self.distance
                sheet.alpha.to = 0; sheet.alpha.pull = 42 // out of the way before the new one is in full view
                old.append(sheet)
                next.shift = Spring(side * Self.distance, to: 0)
                next.alpha = Spring(0, to: 1, pull: 24)
            } else {
                (next.shift, next.alpha) = (sheet.shift, sheet.alpha)
                sheet.removeFromSuperview()
            }
        }
        sheet = next
        addSubview(next, positioned: .below, relativeTo: track)
        // Whatever on the page moves with where you look from.
        drifting = []; func find(_ v: NSView) { if let d = v as? Drifts { drifting.append(d) }; v.subviews.forEach(find) }; find(content); looked = .zero
        for (i, t) in tabs.enumerated() { t.on = i == tab }
        if let tab {
            let f = tabs[tab].frame
            if pillAlpha.to == 0 { pillX = Spring(f.minX); pillWide = Spring(f.width) } // it appears in place
            pillX.to = f.minX; pillWide.to = f.width
        }
        pillAlpha.to = tab == nil ? 0 : 1
        if !window.isVisible || tall.x == 0 { tall = Spring(size.height) }
        tall.to = size.height
        next.layoutSubtreeIfNeeded()
        next.place()
        if moves { start() } else { settle() }
    }

    // MARK: Where you look from

    private var drifting: [Drifts] = [], looked = CGPoint.zero, area: NSTrackingArea?
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        guard area == nil else { return }
        area = NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area!)
    }
    override func mouseMoved(with event: NSEvent) { let p = convert(event.locationInWindow, from: nil); drift(CGPoint(x: p.x / bounds.width * 2 - 1, y: 1 - p.y / bounds.height * 2)) }
    override func mouseExited(with event: NSEvent) { drift(.zero) }
    func drift(_ p: CGPoint) {
        guard !drifting.isEmpty, Self.moves || p == .zero, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion || p == .zero else { return }
        // Moves too small to see are left out.
        guard p == .zero ? looked != .zero : hypot(p.x - looked.x, p.y - looked.y) > 0.03 else { return }
        looked = p
        drifting.forEach { $0.drift(p) }
    }

    private func start() {
        guard link == nil else { return }
        // Everything is drawn before the first step, so the clock starts on something ready to move.
        place()
        window?.displayIfNeeded()
        CATransaction.flush()
        last = nil
        link = displayLink(target: self, selector: #selector(tock))
        link?.add(to: .main, forMode: .common)
    }

    @objc private func tock(_ link: CADisplayLink) {
        let dt = last.map { link.targetTimestamp - $0 } ?? link.duration
        last = link.targetTimestamp
        step(CGFloat(max(0, min(dt, 1 / 30)))) // if the Mac is busy it slows down rather than jumps
    }

    /// Moves everything on by a moment. The tests call this too.
    func step(_ dt: CGFloat) {
        guard window?.isVisible == true else { return settle() }
        for s in old + [sheet].compactMap({ $0 }) { s.shift.step(dt); s.alpha.step(dt) }
        old.removeAll { s in
            guard s.alpha.x < 0.01 else { return false }
            s.removeFromSuperview()
            return true
        }
        pillX.step(dt); pillWide.step(dt); pillAlpha.step(dt); tall.step(dt)
        if resting { settle() } else { place() }
    }
    var resting: Bool { old.isEmpty && (sheet.map { $0.shift.rests() && $0.alpha.rests(0.004) } ?? true) && pillX.rests() && pillWide.rests() && pillAlpha.rests(0.004) && tall.rests() }

    /// Straight to the end.
    func settle() {
        link?.invalidate(); link = nil
        old.forEach { $0.removeFromSuperview() }; old = []
        sheet?.shift.settle(); sheet?.alpha.settle()
        pillX.settle(); pillWide.settle(); pillAlpha.settle(); tall.settle()
        place()
    }

    private func place() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        for s in old { s.place() }
        sheet?.place()
        pill.frame = NSRect(x: pillX.x, y: 10, width: pillWide.x, height: 28)
        pill.layer?.opacity = Float(max(0, min(1, pillAlpha.x)))
        guard let window else { return }
        let scale = window.backingScaleFactor, height = (tall.x * scale).rounded() / scale
        if window.frame.height != height || window.frame.width != bounds.width { // the top stays where it is
            let f = window.frame
            window.setFrame(NSRect(x: f.minX, y: f.maxY - height, width: frame.width, height: height), display: false)
        }
    }

    private final class Lozenge: NSView {
        private let slab = Slab()
        override init(frame: NSRect) { super.init(frame: frame); wantsLayer = true; layer!.addSublayer(slab); slab.rise(to: 1, over: 0) }
        required init?(coder: NSCoder) { fatalError() }
        override var wantsUpdateLayer: Bool { true }
        override func updateLayer() { slab.dress(effectiveAppearance) }
        override func setFrameSize(_ s: NSSize) { super.setFrameSize(s); slab.place(NSRect(origin: .zero, size: s)) }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
    /// The shallow groove the pill slides in.
    private final class Track: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
        override func draw(_ dirtyRect: NSRect) { Touch.well(bounds, radius: bounds.height / 2, dark: Touch.dark(effectiveAppearance)) }
    }
}

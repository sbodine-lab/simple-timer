import AppKit

/// Rows of grass tiles. Finished sessions stand on theirs; the rest are waiting.
final class StreetView: NSView, Drifts {
    func drift(_ p: CGPoint) { layer?.shift(p.x * 2, p.y * 1.5) }
    var onRemove: (Session) -> Void = { _ in }
    private var buildings: [NSView] = [], plots: [NSView] = []
    var count: Int { plots.count }
    /// New plots pop up after the ones that were there.
    func arrive(after n: Int) {
        guard Feel.on, n < plots.count else { return }
        for (i, p) in plots[n...].enumerated() { bounce(p, from: -12, delay: Double(i) * 0.05) }
        Feel.enter(Array(plots[n...]), step: 0.05, rise: 0)
    }

    init(_ sessions: [Session], plots: Int, prize: String?, width: CGFloat, oneRow: Bool = false, snowy: Bool = false, present: Int? = nil) {
        let built = Array(sessions.suffix(prize == nil ? 12 : 11))
        let count = built.count + plots + (prize == nil ? 0 : 1)
        // Up to five in one row, then two or three rows of the same length.
        let rows = count <= 5 || oneRow ? 1 : count <= 8 ? 2 : 3, columns = Int((Double(count) / Double(rows)).rounded(.up))
        let side = min(oneRow ? 92 : count <= 2 ? 150 : 128, width / CGFloat(columns)), step = side * 0.72
        // Nothing built yet, so no room is needed above the grass.
        let height = (built.isEmpty ? side * 0.62 : side) + step * CGFloat(rows - 1)
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: height))
        widthAnchor.constraint(equalToConstant: width).isActive = true
        heightAnchor.constraint(equalToConstant: height).isActive = true
        for i in 0..<count {
            let row = i / columns, inRow = min(columns, count - row * columns)
            let spot = NSRect(x: (width - side * CGFloat(inRow)) / 2 + side * CGFloat(i % columns), y: step * CGFloat(rows - 1 - row), width: side, height: side)
            let waiting = i >= count - plots - (prize == nil ? 0 : 1) && prize == nil
            let shade = Shade(spot, strong: !waiting)
            addSubview(shade); shades.append(shade)
            let ground = Picture("plot", spot, false, faint: waiting)
            addSubview(ground)
            self.plots.append(ground)
            defer { stands.append(subviews.suffix(from: subviews.firstIndex(of: ground)!).map { $0 }) }
            if i == present, i >= built.count { // the session that earns the next present
                let box = Picture("present", spot, false, faint: true)
                box.toolTip = "A present for Pip"
                addSubview(box)
            }
            guard i < built.count || prize != nil else { continue }
            // A snowy roof on a white page needs something behind it to be seen against.
            shades[i].behind(Picture.look(i < built.count ? built[i].icon : prize!, side, snowy), key: (snowy ? "snowy " : "") + (i < built.count ? built[i].icon : prize!))
            let v = Picture(i < built.count ? built[i].icon : prize!, spot, snowy, grounded: true)
            if i < built.count {
                let s = built[i]
                v.toolTip = "\(s.label), \(spoken((s.seconds / 60).rounded() * 60)), \(s.at.formatted(date: .omitted, time: .shortened))"
                v.menu = NSMenu()
                v.menu!.addItem(ActionItem("Remove this session") { [weak self] in self?.onRemove(s) })
            }
            addSubview(v)
            if i < built.count, built[i].flag { addSubview(Picture("flag", spot, snowy)) }
            buildings.append(v)
        }
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("\(built.count) built, \(plots) to go")
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    // MARK: Being touched

    /// Each plot with everything standing on it, and its shadow, which stays on the page.
    private var stands: [[NSView]] = [], shades: [Shade] = []
    private(set) var near: Int?, held: Int?
    func plot(at p: NSPoint) -> Int? {
        stands.indices.last { i in // the ones in front come last
            let r = stands[i][0].frame, x = abs(p.x - r.midX) / (r.width / 2), y = (p.y - r.minY) / r.height
            return x < 0.92 && y > 0.06 && y < (stands[i].count > 1 ? 0.88 : 0.6)
        }
    }
    /// Near it comes up off the page, held it is pushed into it.
    func touch(near n: Int?, held h: Int?) {
        guard n != near || h != held else { return }
        let was = Set([near, held].compactMap { $0 }), now = Set([n, h].compactMap { $0 })
        near = n; held = h
        for i in was.union(now) where stands.indices.contains(i) {
            let up: CGFloat = !Feel.on ? 0 : held == i ? -2.5 : near == i ? 5 : 0
            for v in stands[i] { v.spring(to: CATransform3DMakeTranslation(0, up, 0), stiffness: held == i ? 1800 : 420, damping: held == i ? 70 : 17) }
            shades[i].lift(up / 5)
        }
    }
    override func mouseMoved(with event: NSEvent) { touch(near: plot(at: convert(event.locationInWindow, from: nil)), held: held) }
    override func mouseEntered(with event: NSEvent) { mouseMoved(with: event) }
    override func mouseExited(with event: NSEvent) { touch(near: nil, held: held) }
    override func mouseDown(with event: NSEvent) {
        guard let i = plot(at: convert(event.locationInWindow, from: nil)) else { return super.mouseDown(with: event) }
        tick()
        PipView.sound(.tap)
        touch(near: i, held: i)
    }
    override func mouseUp(with event: NSEvent) { touch(near: plot(at: convert(event.locationInWindow, from: nil)), held: nil) }

    private final class Shade: NSView {
        private let strong: Bool
        init(_ spot: NSRect, strong: Bool) {
            self.strong = strong
            super.init(frame: spot.insetBy(dx: -spot.width * Touch.pad, dy: -spot.width * Touch.pad).offsetBy(dx: 0, dy: -spot.width * 0.045))
            wantsLayer = true
            layer!.contents = Touch.shade(of: Icon.at(spot.width, "plot"), side: spot.width, key: "plot")
            layer!.contentsScale = 2
            layer!.opacity = strong ? 0.9 : 0.6
        }
        required init?(coder: NSCoder) { fatalError() }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        /// The faint shape of a building, right behind it.
        func behind(_ image: NSImage, key: String) {
            let l = CALayer(), side = bounds.width / (1 + Touch.pad * 2)
            l.contents = Touch.shade(of: image, side: side, key: key)
            l.contentsScale = 2
            l.frame = bounds.offsetBy(dx: 0, dy: side * 0.03)
            l.opacity = 0.5
            layer!.addSublayer(l)
        }
        /// The higher it is, the wider and paler; pushed down it is tight and dark.
        func lift(_ h: CGFloat) {
            let s = 1 + 0.05 * h, x = bounds.midX, y = bounds.midY
            CATransaction.begin()
            CATransaction.setAnimationDuration(Feel.on ? 0.18 : 0)
            layer!.opacity = Float((strong ? 0.9 : 0.6) - 0.22 * h)
            CATransaction.commit()
            spring(to: CATransform3DTranslate(CATransform3DScale(CATransform3DMakeTranslation(x, y - 2 * max(0, h), 0), s, s, 1), -x, -y, 0), stiffness: 420, damping: 26)
        }
    }
    required init?(coder: NSCoder) { fatalError() }

    /// The newest building lands with a small bounce. When the goal is met, each one hops in turn.
    func celebrate(all: Bool) {
        tick()
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        if !all { buildings.last.map { bounce($0, from: 34, delay: 0) }; return }
        for (i, b) in buildings.enumerated() { bounce(b, from: i == buildings.count - 1 ? 34 : 10, delay: Double(i) * 0.06) }
    }

    private func bounce(_ v: NSView, from height: CGFloat, delay: Double) {
        guard let layer = v.layer else { return }
        let a = CASpringAnimation(keyPath: "transform.translation.y")
        a.fromValue = isFlipped ? -height : height
        a.toValue = 0
        a.stiffness = 320; a.damping = 13; a.mass = 0.8
        a.duration = min(a.settlingDuration, 0.8)
        a.beginTime = CACurrentMediaTime() + delay
        a.fillMode = .backwards
        layer.add(a, forKey: "land")
    }

    private final class Picture: NSView {
        private let image: NSImage, faint: Bool, grounded: Bool
        static func look(_ name: String, _ side: CGFloat, _ snowy: Bool) -> NSImage {
            let snow = snowy ? TownArt.image(name, .snowyDay) : nil
            return snow.map { i in Icon.fit(side, "snowy " + name) { NSImage(cgImage: i, size: NSSize(width: i.width, height: i.height)) } } ?? Icon.at(side, name)
        }
        init(_ name: String, _ frame: NSRect, _ snowy: Bool, faint: Bool = false, grounded: Bool = false) {
            image = Self.look(name, frame.width, snowy)
            self.faint = faint
            self.grounded = grounded
            super.init(frame: frame)
            wantsLayer = true
        }
        required init?(coder: NSCoder) { fatalError() }
        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func draw(_ dirtyRect: NSRect) {
            if grounded { // a soft shadow where it meets the grass
                let w = bounds.width, r = NSRect(x: w * 0.2, y: w * 0.1, width: w * 0.62, height: w * 0.3)
                NSGraphicsContext.saveGraphicsState()
                let t = NSAffineTransform()
                t.translateX(by: r.midX, yBy: r.midY); t.scaleX(by: 1, yBy: r.height / r.width); t.concat()
                NSGradient(colors: [NSColor(white: 0.1, alpha: 0.3), NSColor(white: 0.1, alpha: 0)])!
                    .draw(fromCenter: .zero, radius: 0, toCenter: .zero, radius: r.width / 2, options: [])
                NSGraphicsContext.restoreGraphicsState()
            }
            image.draw(in: bounds, alpha: faint ? 0.8 : 1)
        }
    }
}

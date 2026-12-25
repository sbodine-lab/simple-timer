import AppKit

/// A present: a small box standing on the page. It gives when pressed, and the lid comes up a crack when you come near.
/// Drawn by Art/present.py as three pictures that lie exactly on top of each other, with room for things in between.
final class PresentBox: SoftButton {
    /// Where the floor is in the picture, from the bottom, and how much of its width is box.
    static let floor: CGFloat = 0.095, wide: CGFloat = 0.785
    private let side: CGFloat
    private let ground = CALayer(), box = CALayer(), back = CALayer(), front = CALayer(), lid = CALayer()
    /// What is in it. In front of the back wall and behind the front one.
    let inside = CALayer()
    override var corner: CGFloat { side * 0.16 }

    init(side: CGFloat, says what: String = "A present for Pip", press: @escaping () -> Void) {
        self.side = side
        super.init("", press: press)
        setFrameSize(NSSize(width: side, height: side))
        size(side, side)
        toolTip = what
        setAccessibilityLabel(what)
        setAccessibilityHelp("Opens it")
        let all = CGRect(x: 0, y: 0, width: side, height: side), dots = Int(side * 2)
        ground.contents = Touch.ground
        ground.frame = CGRect(x: side * 0.08, y: side * 0.035, width: side * 0.86, height: side * 0.17)
        box.bounds = all; box.anchorPoint = CGPoint(x: 0.5, y: Self.floor); box.position = CGPoint(x: side / 2, y: side * Self.floor)
        inside.frame = all
        for (l, name) in [(back, "gift-back"), (front, "gift-front"), (lid, "gift-lid")] { l.contents = Icon.cut([name], dots); l.frame = all }
        lid.anchorPoint = CGPoint(x: 0.12, y: 0.52); lid.position = CGPoint(x: side * 0.12, y: side * 0.52)
        for l in [back, inside, front, lid] { box.addSublayer(l) }
        layer!.addSublayer(ground); layer!.addSublayer(box)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ dirtyRect: NSRect) {}

    override func feel(near: Bool, down: Bool) {
        guard Feel.on, !opened else { return }
        box.spring(to: down ? CATransform3DMakeScale(1.045, 0.93, 1) : near ? CATransform3DMakeScale(1.02, 1.02, 1) : CATransform3DIdentity, stiffness: down ? 1500 : 420, damping: down ? 60 : 15)
        lid.spring(to: near && !down ? CATransform3DRotate(CATransform3DMakeTranslation(0, side * 0.018, 0), 0.075, 0, 0, 1) : CATransform3DIdentity, stiffness: down ? 1500 : 320, damping: down ? 60 : 13)
    }

    /// A small shake of its own when it has just come.
    func arrive(after delay: Double = 0) {
        guard Feel.on else { return }
        let a = CASpringAnimation(keyPath: "transform")
        a.fromValue = CATransform3DMakeScale(0.2, 0.2, 1); a.toValue = CATransform3DIdentity
        a.stiffness = 300; a.damping = 14; a.mass = 1; a.duration = min(a.settlingDuration, 0.8)
        a.beginTime = CACurrentMediaTime() + delay; a.fillMode = .backwards
        let b = CABasicAnimation(keyPath: "opacity")
        b.fromValue = 0; b.duration = 0.2; b.beginTime = a.beginTime; b.fillMode = .backwards
        box.add(a, forKey: "arrive"); ground.add(b, forKey: "arrive")
    }

    private(set) var opened = false
    /// The lid goes up and away, and what was in there comes out to `to`, in this view's own points. Takes `Self.opening` seconds.
    static let opening = 0.80
    func open(_ things: [CGImage?], to: [CGPoint], size: CGFloat) {
        opened = true
        guard Feel.on else { return }
        let now = CACurrentMediaTime(), up = side
        box.removeAllAnimations(); lid.removeAllAnimations()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        box.transform = CATransform3DIdentity; lid.transform = CATransform3DIdentity; lid.opacity = 0
        // The box is pushed down by the lid leaving, and comes back.
        let b = CAKeyframeAnimation(keyPath: "transform")
        b.values = (0...40).map { i -> CATransform3D in
            let t = Double(i) / 40 * 0.62, s = -0.10 * bump(t, 0, 0.20) + 0.055 * bump(t, 0.16, 0.38) - 0.02 * bump(t, 0.34, 0.58)
            return CATransform3DMakeScale(1 - 0.6 * s, 1 + s, 1)
        }
        b.duration = 0.62
        box.add(b, forKey: "open")
        let l = CAKeyframeAnimation(keyPath: "transform"), f = CAKeyframeAnimation(keyPath: "opacity")
        l.values = (0...40).map { i -> CATransform3D in
            let t = Double(i) / 40 * 0.62, k = ramp(t, 0.05, 0.62), out = 1 - pow(1 - k, 2.2)
            return CATransform3DRotate(CATransform3DMakeTranslation(-up * 0.30 * out, up * (0.62 * out - 0.30 * k * k), 0), 0.95 * out, 0, 0, 1)
        }
        f.values = [1, 1, 0]; f.keyTimes = [0, 0.55, 1]
        for a in [l, f] { a.duration = 0.62 }
        lid.add(l, forKey: "open"); lid.add(f, forKey: "fade")
        // Up out of the box first, then each to its place.
        for (i, (thing, end)) in zip(things, to).enumerated() {
            let t = CALayer(), start = CGPoint(x: side * (0.5 + (to.count < 2 ? 0 : i == 0 ? -0.10 : 0.10)), y: side * 0.36), late = 0.10 + 0.05 * Double(i), n = 48, long = Self.opening - late
            t.contents = thing
            t.bounds = CGRect(x: 0, y: 0, width: size, height: size)
            t.position = end; t.opacity = 0
            inside.addSublayer(t)
            let top = CGPoint(x: start.x + (end.x - start.x) * 0.22, y: max(side * 1.02, end.y + size * 0.12))
            let p = CAKeyframeAnimation(keyPath: "position"), g = CAKeyframeAnimation(keyPath: "transform"), o = CAKeyframeAnimation(keyPath: "opacity")
            p.values = (0...n).map { j -> NSValue in // a curve through the air, quick at first
                let k = smooth(pow(Double(j) / Double(n), 0.8)), a = (1 - k) * (1 - k), b = 2 * k * (1 - k), c = k * k
                return NSValue(point: CGPoint(x: start.x * a + top.x * b + end.x * c, y: start.y * a + top.y * b * 1.12 + end.y * c))
            }
            g.values = (0...n).map { j -> CATransform3D in
                let k = Double(j) / Double(n), s = 0.34 + 0.66 * smooth(ramp(k, 0, 0.75)) + 0.06 * bump(k, 0.6, 1)
                return CATransform3DRotate(CATransform3DMakeScale(s, s, 1), (i == 0 ? 0.35 : -0.35) * bump(k, 0, 0.9), 0, 0, 1)
            }
            o.values = [0, 1, 1, 0]; o.keyTimes = [0, 0.06, 0.88, 1]
            for a in [p, g, o] { a.duration = long; a.beginTime = now + late; t.add(a, forKey: a.keyPath) }
        }
        CATransaction.commit()
    }
}

/// One of the two things in a present: Pip wearing it, on a card that comes up to you.
final class ChoiceTile: SoftButton {
    static let shape = NSSize(width: 186, height: 246), big: CGFloat = 172
    /// Where he stands. Without a hat on either card, both stand in the middle of the room there is.
    let foot: CGFloat
    let gift: Gift, pip: PipView
    private let slab = Slab(), name: NSTextField
    override var corner: CGFloat { 30 }

    init(_ gift: Gift, _ wearing: [String], hats: Bool, press: @escaping () -> Void) {
        self.gift = gift
        foot = hats ? 54 : 70
        pip = PipView(.happy, wearing, side: Self.big, tall: true)
        name = NSTextField(labelWithString: gift.name)
        super.init("", press: press)
        setFrameSize(Self.shape); size(Self.shape.width, Self.shape.height)
        layer!.addSublayer(slab)
        slab.rise(to: 1, over: 0)
        name.font = roundedFont(17, .semibold); name.alignment = .center
        name.frame = NSRect(x: 8, y: 16, width: Self.shape.width - 16, height: 22)
        pip.translatesAutoresizingMaskIntoConstraints = true
        pip.setFrameOrigin(NSPoint(x: (Self.shape.width - pip.frame.width) / 2, y: foot))
        addSubview(name); addSubview(pip)
        setAccessibilityLabel(gift.name)
        setAccessibilityHelp("Gives this one to Pip")
    }
    required init?(coder: NSCoder) { fatalError() }
    override var acceptsFirstResponder: Bool { true }
    override func draw(_ dirtyRect: NSRect) { slab.place(bounds.insetBy(dx: 3, dy: 5), radius: 28); slab.dress(effectiveAppearance) }
    override func feel(near: Bool, down: Bool) {
        slab.pressed = down
        slab.rise(to: down ? 1 : near ? 2.6 : 1)
        if near, !was { pip.mood = .cheer; pip.hop(0.08) } else if !near, was { pip.mood = .happy }
        was = near
        guard Feel.on else { return }
        let x = bounds.midX, y = bounds.midY, s: CGFloat = down ? 0.975 : near ? 1.015 : 1
        spring(to: CATransform3DTranslate(CATransform3DScale(CATransform3DMakeTranslation(x, y + (near && !down ? 3 : 0), 0), s, s, 1), -x, -y, 0), stiffness: down ? 1400 : 420, damping: down ? 60 : 20)
    }
    private var was = false
    /// Moving to it with the keys is like coming near.
    override func becomeFirstResponder() -> Bool { feel(near: true, down: false); return super.becomeFirstResponder() }
    override func resignFirstResponder() -> Bool { if !hot { feel(near: false, down: false) }; return super.resignFirstResponder() }
    override func keyDown(with event: NSEvent) { if [36, 76, 49].contains(event.keyCode) { performClick(nil) } else { super.keyDown(with: event) } }
}

/// The page a present is opened on: the box, the two things from it, and Pip with the one you gave him.
/// Nothing is his until you pick it, so closing the window on the way loses nothing.
final class Unwrapping: NSView {
    enum Step { case closed, pick, his }
    private(set) var step = Step.closed
    static let size = NSSize(width: 380, height: 412)
    private let app: AppDelegate, done: () -> Void
    private var game: Game { app.game }
    private let title = NSTextField(labelWithString: ""), line = NSTextField(labelWithString: "")
    private let inside: [Gift]
    private var box: PresentBox!, watcher: PipView!, button: BubbleButton?
    private(set) var tiles: [ChoiceTile] = [], pip: PipView?
    /// Everything stands on this line, above the words.
    private static let floor: CGFloat = 142

    init(_ app: AppDelegate, done: @escaping () -> Void) {
        self.app = app; self.done = done
        let next = app.game.nextPresent
        inside = next?.inside ?? []
        super.init(frame: NSRect(origin: .zero, size: Self.size))
        wantsLayer = true
        widthAnchor.constraint(equalToConstant: Self.size.width).isActive = true
        heightAnchor.constraint(equalToConstant: Self.size.height).isActive = true
        for (l, y, h) in [(title, 88.0, 34.0), (line, 66, 18)] { l.alignment = .center; l.frame = NSRect(x: 0, y: y, width: Self.size.width, height: h); addSubview(l) }
        line.font = roundedFont(13, .medium); line.textColor = .secondaryLabelColor
        let n = next?.at ?? 0
        say("Is that for ME?!", n == 1 ? "For your first session" : "For \(n) sessions")

        // The two stand together in the middle.
        let big: CGFloat = 212, small: CGFloat = 138
        box = PresentBox(side: big) { [weak self] in self?.open() }
        box.translatesAutoresizingMaskIntoConstraints = true
        watcher = PipView(.happy, game.wearing, side: small) { [weak self] in self?.app.sounds.play(.pip) }
        watcher.translatesAutoresizingMaskIntoConstraints = true
        let boxWide = big * PresentBox.wide, all = boxWide + 10 + small * PipView.dot, left = (Self.size.width - all) / 2
        box.setFrameOrigin(NSPoint(x: left - big * (1 - PresentBox.wide) / 2, y: Self.floor - big * PresentBox.floor))
        watcher.setFrameOrigin(NSPoint(x: left + boxWide + 10 - small * (1 - PipView.dot) / 2, y: Self.floor + 6))
        addSubview(watcher); addSubview(box)
        watcher.interest = box
        put("Open it") { [weak self] in self?.box.performClick(nil) }
    }
    required init?(coder: NSCoder) { fatalError() }

    private func say(_ s: String, _ more: String) {
        title.stringValue = s; title.font = largest(s); line.stringValue = more
    }
    /// The biggest of the usual size that fits on one line.
    private func largest(_ s: String) -> NSFont {
        for n in stride(from: 26.0, to: 17, by: -1) { let f = roundedFont(n, .bold); if NSAttributedString(string: s, attributes: [.font: f]).size().width <= Self.size.width - 4 { return f } }
        return roundedFont(17, .bold)
    }
    private func put(_ s: String, _ press: @escaping () -> Void) {
        button?.removeFromSuperview()
        let b = BubbleButton(s, press: press)
        b.translatesAutoresizingMaskIntoConstraints = false
        addSubview(b)
        NSLayoutConstraint.activate([b.centerXAnchor.constraint(equalTo: centerXAnchor), b.bottomAnchor.constraint(equalTo: bottomAnchor)])
        button = b
    }

    // MARK: One step after the other

    /// With less motion everything only fades.
    private func fade(_ v: NSView, to a: CGFloat, over seconds: Double = 0.18, after delay: Double = 0) {
        guard Stage.moves, window?.isVisible == true, let layer = v.layer else { v.alphaValue = a; return }
        let f = CABasicAnimation(keyPath: "opacity")
        f.fromValue = v.alphaValue; f.toValue = a; f.duration = seconds; f.beginTime = CACurrentMediaTime() + delay; f.fillMode = .backwards
        v.alphaValue = a
        layer.add(f, forKey: "fade")
    }
    private func after(_ seconds: Double, _ run: @escaping () -> Void) { if Feel.on { DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: run) } else { run() } }

    func open() {
        guard step == .closed, !inside.isEmpty else { return }
        app.sounds.play(.up)
        step = inside.count > 1 ? .pick : .his
        button?.removeFromSuperview(); button = nil
        watcher.interest = nil
        watcher.mood = .wow
        watcher.hop(0.09)
        watcher.look(at: convert(NSPoint(x: bounds.midX, y: bounds.maxY), to: nil))
        guard inside.count > 1 else { // one big thing, and it is on him before you know it
            box.layer!.zPosition = 2
            let to = NSPoint(x: bounds.midX, y: Self.floor + 100)
            box.open([picture(inside[0])], to: [box.convert(to, from: self)], size: 120)
            after(PresentBox.opening * 0.55) { [weak self] in self?.clear() }
            after(PresentBox.opening - 0.08) { [weak self] in guard let self else { return }; his(inside[0], from: nil) }
            return
        }
        let w = ChoiceTile.shape.width, gap: CGFloat = 8, left = (bounds.width - w * 2 - gap) / 2
        let looks = inside.map(game.showing), hats = looks.contains(where: Pip.hat)
        tiles = inside.enumerated().map { i, g in
            let t = ChoiceTile(g, looks[i], hats: hats) { [weak self] in self?.pick(g) }
            t.translatesAutoresizingMaskIntoConstraints = true
            t.setFrameOrigin(NSPoint(x: left + CGFloat(i) * (w + gap), y: Self.floor + 12))
            return t
        }
        box.layer!.zPosition = 2
        box.open(inside.map(picture), to: tiles.map { box.convert(NSPoint(x: $0.frame.midX, y: $0.frame.minY + $0.foot + ChoiceTile.big * PipView.middle), from: self) }, size: 92)
        after(0.38) { [weak self] in
            guard let self, step == .pick else { return }
            clear()
            for t in tiles { addSubview(t); fade(t, to: 1, from: 0) }
            say("Which one should I wear?", "Pick one. The other will come back another day.")
            for l in [title, line] { fade(l, to: 1, from: 0) }
            if Feel.on { for t in tiles { t.pip.alphaValue = 0 } }
        }
        after(PresentBox.opening - 0.10) { [weak self] in
            guard let self, step == .pick else { return }
            for (i, t) in tiles.enumerated() where Feel.on { after(Double(i) * 0.05) { t.pip.alphaValue = 1; t.pip.pop() } }
            if window?.isKeyWindow == true { window?.makeFirstResponder(self) }
            NSAccessibility.post(element: self, notification: .layoutChanged, userInfo: [.uiElements: tiles])
        }
    }
    private func fade(_ v: NSView, to a: CGFloat, from b: CGFloat) { v.wantsLayer = true; v.alphaValue = b; fade(v, to: a) }
    private func picture(_ g: Gift) -> CGImage? { Icon.thumb(g.pictures(eyes: false), 156) }
    /// The box has done its work.
    private func clear() { for v in [box, watcher] as [NSView] where v.superview != nil { fadeOut(v) } }
    private func fadeOut(_ v: NSView) {
        guard Feel.on else { v.removeFromSuperview(); return }
        if v === box { box.leave() } else { fade(v, to: 0) }
        after(PresentBox.opening) { v.removeFromSuperview() }
    }

    private func pick(_ g: Gift) {
        guard step == .pick else { return }
        step = .his
        let from = tiles.first { $0.gift == g }
        his(g, from: from)
    }

    /// Pip has it on, and is glad.
    private func his(_ g: Gift, from tile: ChoiceTile?) {
        guard game.choose(g) else { return done() }
        app.dressPip()
        app.sounds.play(.land)
        let side: CGFloat = 238, p = PipView(.cheer, game.wearing, side: side, tall: true) { [app] in app.sounds.play(.pip) }
        p.translatesAutoresizingMaskIntoConstraints = true
        p.setFrameOrigin(NSPoint(x: (bounds.width - side) / 2, y: Self.floor + 10))
        let start = tile.map { convert($0.pip.frame, from: $0) }
        for t in tiles { if t === tile { t.pip.isHidden = true }; fade(t, to: 0, over: 0.14); after(0.2) { t.removeFromSuperview() } }
        addSubview(p)
        pip = p
        if let start, Feel.on, let layer = p.layer { // the one on the card comes up to you
            let k = start.width / side, a = CASpringAnimation(keyPath: "transform")
            a.fromValue = CATransform3DScale(CATransform3DMakeTranslation(start.minX - p.frame.minX, start.minY - p.frame.minY, 0), k, k, 1)
            a.toValue = CATransform3DIdentity
            a.stiffness = 210; a.damping = 21; a.mass = 1; a.duration = min(a.settlingDuration, 0.7)
            layer.add(a, forKey: "come")
        } else if Feel.on { p.pop() } else { fade(p, to: 1, from: 0) }
        after(tile == nil ? 0.5 : 0.30) { [weak p] in p?.finish(.small(.leap)) }
        say(g.hooray, "")
        fade(title, to: 1, from: 0)
        put("Love it") { [weak self] in self?.app.sounds.play(.day); self?.done() }
        if let button { fade(button, to: 1, from: 0) }
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [.announcement: g.hooray, .priority: NSAccessibilityPriorityLevel.high.rawValue])
        if window?.isKeyWindow == true { window?.makeFirstResponder(self) }
    }

    // MARK: Keys

    override var acceptsFirstResponder: Bool { true }
    /// The arrows and Tab go from one to the other. Return or Space takes it.
    override func keyDown(with event: NSEvent) {
        guard step == .pick, tiles.count == 2, [123, 124, 48].contains(event.keyCode) else { return super.keyDown(with: event) }
        let now = tiles.firstIndex { $0 === window?.firstResponder }
        window?.makeFirstResponder(tiles[event.keyCode == 123 ? 0 : event.keyCode == 124 ? 1 : now == 0 ? 1 : 0])
    }
}

extension PresentBox {
    /// Out of sight once it is empty.
    func leave() {
        for l in layer!.sublayers ?? [] {
            for part in l === box ? [back, front] : [l] {
                let f = CABasicAnimation(keyPath: "opacity")
                f.fromValue = part.presentation()?.opacity ?? part.opacity; f.toValue = 0; f.duration = 0.2
                CATransaction.begin(); CATransaction.setDisableActions(true); part.opacity = 0; CATransaction.commit()
                part.add(f, forKey: "leave")
            }
        }
    }
}

extension Today {
    /// What he got from work, a world or a holiday.
    static func arrival(_ new: [Gift]) -> String {
        new.count == 1 ? new[0].hooray : new.count == 2 ? "Pip got \(new[0].a) and \(new[1].a)!" : "Pip got \(["no", "one", "two", "three", "four"][min(4, new.count)]) new things!"
    }
}

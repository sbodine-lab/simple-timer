import AppKit

/// Pip, the little dot who keeps you company. Likes things where they belong: you at your work, and twelve at the top.
/// So Pip can't be knocked over, only rocked, and always ends up the right way round. Finishing something is worth one
/// proud turn, like a hand going once round the clock. Left alone Pip nods off, and on waking looks away as if nothing happened.
/// Drawn by Art/make-icons.py: one picture for each mood,
/// and each thing to wear as a picture of its own that fits over all of them.
enum Mood: String {
    /// `doubt` is the flat look a place like YouTube gets, `push` is for carrying something heavy.
    case happy, hello, work, rest, cheer, wait, wow, doubt, push
    /// How wide and tall the dot is: it sinks when resting, shrinks a little when left alone and grows when glad.
    var pose: (wide: CGFloat, tall: CGFloat) {
        switch self {
        case .rest: return (1.05, 0.92)
        case .wait: return (0.93, 0.93)
        case .hello, .cheer: return (1.02, 1.02)
        case .wow: return (1.04, 1.04)
        case .push: return (1.04, 0.95)
        case .happy, .work, .doubt: return (1, 1)
        }
    }
}

/// Something Pip gets after a number of finished sessions.
struct Gift: Equatable {
    enum Spot { case head, face, neck, skin }
    let id: String, title: String, at: Int, spot: Spot

    static let santa = Gift(id: "santa", title: "Santa hat", at: 0, spot: .head), witch = Gift(id: "witch", title: "witch hat", at: 0, spot: .head)
    static let bunny = Gift(id: "bunny", title: "pair of bunny ears", at: 0, spot: .head), hearts = Gift(id: "hearts", title: "pair of heart glasses", at: 0, spot: .face)
    /// What only a time of year brings.
    static let extras = [santa, witch, bunny, hearts]
    static let gold = Gift(id: "gold", title: "golden shine", at: 100, spot: .skin)
    /// Close together at first, then further apart.
    static let all = [
        Gift(id: "flower", title: "flower", at: 1, spot: .head), Gift(id: "bow", title: "bow tie", at: 3, spot: .neck),
        Gift(id: "glasses", title: "pair of glasses", at: 6, spot: .face), Gift(id: "party", title: "party hat", at: 10, spot: .head),
        Gift(id: "scarf", title: "scarf", at: 15, spot: .neck), Gift(id: "straw", title: "straw hat", at: 22, spot: .head),
        Gift(id: "medal", title: "medal", at: 30, spot: .neck), Gift(id: "grad", title: "graduation cap", at: 40, spot: .head),
        Gift(id: "tophat", title: "top hat", at: 52, spot: .head), Gift(id: "crown", title: "crown", at: 70, spot: .head), gold,
    ]
}

enum Pip {
    /// The colors to pick from. Gold has to be earned.
    enum Tone: String, CaseIterable {
        case coral, sky, mint, lilac, night
        var color: NSColor {
            switch self {
            case .coral: return NSColor(srgbRed: 1, green: 0.30, blue: 0.38, alpha: 1)
            case .sky: return NSColor(srgbRed: 0.36, green: 0.62, blue: 0.98, alpha: 1)
            case .mint: return NSColor(srgbRed: 0.27, green: 0.79, blue: 0.66, alpha: 1)
            case .lilac: return NSColor(srgbRed: 0.69, green: 0.52, blue: 0.97, alpha: 1)
            case .night: return NSColor(srgbRed: 0.28, green: 0.32, blue: 0.56, alpha: 1)
            }
        }
        var mark: [String] { self == .coral ? [] : ["tone-" + rawValue] }
    }
    /// Something that stands above the dot.
    static func hat(_ wearing: [String]) -> Bool {
        for g in Gift.extras + Gift.all where g.spot == .head && g.id != "flower" && wearing.contains(g.id) { return true }
        return false
    }

    /// Pip whole, or in the three parts that move on their own: everything behind the eyes, the eyes, and what sits in front of them.
    enum Part: String { case whole, body, eyes, front }
    private static var pictures: [String: NSImage] = [:]
    static func picture(_ mood: Mood, _ wearing: [String], _ part: Part = .whole) -> NSImage {
        let all = Gift.extras + Gift.all, things = all.filter { wearing.contains($0.id) && $0 != .gold }
        let skin = wearing.contains("gold") ? "gold-" : wearing.first { $0.hasPrefix("tone-") }.map { $0 + "-" } ?? "pip-"
        let key = part.rawValue + mood.rawValue + things.map(\.id).joined(separator: "+") + skin
        if let p = pictures[key] { return p }
        let layers: [String]
        switch part {
        case .whole: layers = [skin + "body", "eyes-" + mood.rawValue] + things.map { "wear-" + $0.id }
        case .body: layers = [skin + "body"] + things.filter { $0.spot != .face }.map { "wear-" + $0.id }
        case .eyes: layers = ["eyes-" + mood.rawValue]
        case .front: layers = things.filter { $0.spot == .face }.map { "wear-" + $0.id }
        }
        let p = NSImage(size: NSSize(width: 640, height: 640))
        p.lockFocus()
        for l in layers { Icon.image(l).draw(in: NSRect(x: 0, y: 0, width: 640, height: 640), alpha: 1) }
        p.unlockFocus()
        pictures[key] = p
        return p
    }
}

/// Pip, somewhere on a page. Large ones breathe, blink and look at the pointer, and can be picked up and let go of.
/// A tap rocks Pip, and three quick ones are worth a turn.
final class PipView: NSView {
    var mood: Mood { didSet { if mood != oldValue { dress() } } }
    var wearing: [String] { didSet { if wearing != oldValue { dress() } } }
    /// Nil lets clicks through to whatever is behind.
    var onTap: (() -> Void)?
    /// The small noises of being picked up and let go.
    static var sound: (Sfx) -> Void = { _ in }
    private let breathes: Bool
    private let eyes = CALayer(), front = CALayer()

    init(_ mood: Mood, _ wearing: [String], side: CGFloat? = nil, onTap: (() -> Void)? = nil) {
        self.mood = mood; self.wearing = wearing; self.onTap = onTap
        breathes = side != nil
        // Without something on its head, the air above the dot is left out.
        let width = side ?? 10
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: width * (Pip.hat(wearing) ? PipView.shape : 0.76)))
        wantsLayer = true
        if let side {
            widthAnchor.constraint(equalToConstant: side).isActive = true
            heightAnchor.constraint(equalToConstant: frame.height).isActive = true
            layer!.addSublayer(eyes); layer!.addSublayer(front)
            dress()
        }
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("Pip")
    }
    required init?(coder: NSCoder) { fatalError() }
    deinit { stopLooking(); nap?.invalidate(); ground?.removeFromSuperlayer() }

    // MARK: Standing on the page

    /// Pip's shadow. It lies on the page beside Pip, not inside, so it stays down when Pip goes up.
    private var ground: CALayer?
    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        ground?.removeFromSuperlayer(); ground = nil
        guard breathes, let page = superview else { return }
        page.wantsLayer = true
        let g = CALayer()
        g.contents = Touch.ground
        g.zPosition = -1
        page.layer?.addSublayer(g)
        ground = g
        cast()
    }
    override func setFrameOrigin(_ p: NSPoint) { super.setFrameOrigin(p); cast() }
    override func setFrameSize(_ s: NSSize) { super.setFrameSize(s); cast() }
    /// `up` is how far off the page: 0 standing, 1 in your hand. Higher up it is wider, paler and further away.
    private func cast(up: CGFloat = 0) {
        guard let ground, let page = superview else { return }
        let w = bounds.width, foot = page.isFlipped ? frame.maxY : frame.minY, down: CGFloat = page.isFlipped ? 1 : -1
        CATransaction.begin(); CATransaction.setDisableActions(true)
        ground.bounds = CGRect(x: 0, y: 0, width: w * (0.60 + 0.16 * up), height: w * (0.13 + 0.05 * up))
        ground.position = CGPoint(x: frame.midX + at.x, y: foot + down * (w * 0.012 - at.y + 9 * up))
        ground.opacity = Float(1 - 0.45 * up)
        CATransaction.commit()
    }
    /// The shadow of a hop: smaller and paler while Pip is in the air.
    private func skip(_ seconds: Double, _ times: [NSNumber], _ off: [CGFloat]) {
        guard let ground, Feel.on else { return }
        for (key, much) in [("opacity", 0.55), ("transform.scale", 0.28)] {
            let a = CAKeyframeAnimation(keyPath: key), base = key == "opacity" ? Double(ground.opacity) : 1
            a.values = off.map { base * (1 - much * Double($0)) }
            a.keyTimes = times; a.duration = seconds
            a.timingFunctions = times.dropFirst().map { _ in .init(name: .easeInEaseOut) }
            ground.add(a, forKey: "skip " + key)
        }
    }
    /// The pictures are square with air around them. As parts of the width: the height with room for a hat,
    /// how wide the dot itself is, and how high up its middle sits.
    static let shape: CGFloat = 0.95, dot: CGFloat = 0.69, middle: CGFloat = 0.36
    /// Where the eyes are in the picture, from the bottom.
    private static let gaze: CGFloat = 0.384

    private var place: NSRect {
        let side = bounds.width, (wide, tall) = mood.pose
        return NSRect(x: side * (1 - wide) / 2, y: -side * 0.045 * tall, width: side * wide, height: side * tall)
    }
    private func image(_ part: Pip.Part) -> NSImage {
        let (wide, tall) = mood.pose
        return Icon.fit(bounds.width * max(wide, tall), "pip " + part.rawValue + (part == .body || part == .front ? "" : mood.rawValue) + wearing.joined(separator: "+")) { Pip.picture(mood, wearing, part) }
    }
    override func draw(_ dirtyRect: NSRect) { image(breathes ? .body : .whole).draw(in: place, alpha: 1) }

    private func dress() {
        needsDisplay = true
        guard breathes else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let r = place
        for (l, part) in [(eyes, Pip.Part.eyes), (front, .front)] {
            l.contents = part == .front && !wearing.contains(where: { w in (Gift.extras + Gift.all).contains { $0.id == w && $0.spot == .face } }) ? nil
                : image(part).cgImage(forProposedRect: nil, context: nil, hints: nil)
            l.bounds = CGRect(origin: .zero, size: r.size)
            l.anchorPoint = CGPoint(x: 0.5, y: Self.gaze)
            l.position = CGPoint(x: r.midX, y: r.minY + r.height * Self.gaze)
        }
        CATransaction.commit()
        blink()
    }

    // MARK: Looking around

    /// Shut or glad eyes are already as small as they get.
    private var open: Bool { [.happy, .work, .wait, .wow].contains(mood) }
    private func blink() {
        eyes.removeAnimation(forKey: "blink")
        guard open, window != nil, Feel.on else { return }
        let a = CAKeyframeAnimation(keyPath: "transform.scale.y")
        a.values = [1, 1, 0.08, 1, 1, 0.08, 1, 1]
        a.keyTimes = [0, 0.49, 0.503, 0.52, 0.955, 0.968, 0.985, 1]
        a.duration = 9
        a.repeatCount = .infinity
        a.timeOffset = 2.4
        a.preferredFrameRateRange = .init(minimum: 30, maximum: 60, preferred: 60)
        eyes.add(a, forKey: "blink")
    }
    private weak var watched: NSView?
    private var area: NSTrackingArea?
    private func startLooking() {
        guard breathes, area == nil, let v = window?.contentView else { return }
        let a = NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        v.addTrackingArea(a)
        watched = v; area = a
    }
    private func stopLooking() {
        if let area { watched?.removeTrackingArea(area) }
        area = nil
    }
    override func mouseMoved(with event: NSEvent) { stir(); look(at: event.locationInWindow) }
    override func mouseEntered(with event: NSEvent) { stir(); look(at: event.locationInWindow) }
    override func mouseExited(with event: NSEvent) { look(at: nil) }
    /// The eyes slide a little towards something in the window.
    func look(at p: NSPoint?) {
        guard breathes, !waking, open || p == nil else { return }
        gaze(at: p, over: 0.18)
    }
    private func gaze(at p: NSPoint?, over seconds: Double) {
        let r = place, home = CGPoint(x: r.midX, y: r.minY + r.height * Self.gaze)
        var to = home
        if let p {
            let q = convert(p, from: nil), dx = q.x - home.x, dy = q.y - home.y, far = hypot(dx, dy), much = min(1, far / 170) * bounds.width
            if far > 1 { to.x += dx / far * much * 0.05; to.y += dy / far * much * 0.04 }
        }
        CATransaction.begin()
        CATransaction.setAnimationDuration(Feel.on ? seconds : 0)
        CATransaction.setAnimationTimingFunction(.init(name: .easeOut))
        eyes.position = to
        CATransaction.commit()
    }

    // MARK: Nodding off

    /// How long nothing has to move before Pip dozes.
    static var drowsy = 45.0
    private var nap: Timer?, stirred = 0.0, waking = false
    private(set) var dozing = false
    private static var now: Double { ProcessInfo.processInfo.systemUptime }
    /// One timer that looks at the clock when it goes off, so moving the pointer costs nothing.
    private func settle(for seconds: Double) {
        nap?.invalidate(); nap = nil
        guard breathes, Feel.on, window?.isOpaque == true else { return }
        let t = Timer(timeInterval: seconds, repeats: false) { [weak self] _ in self?.doze() }
        t.tolerance = 2
        RunLoop.main.add(t, forMode: .common)
        nap = t
    }
    func doze() {
        let left = Self.drowsy - (Self.now - stirred)
        guard left <= 0.05 else { return settle(for: left) }
        guard mood == .happy, resting, window?.isVisible == true else { return settle(for: Self.drowsy) }
        dozing = true
        usual = mood
        gaze(at: nil, over: 0.3)
        mood = .rest
        layer?.removeAnimation(forKey: "breath"); breathe()
    }
    /// Something moved. A sleeping Pip jumps, then looks away as if it had been awake all along.
    private func stir() {
        stirred = Self.now
        guard dozing else { return }
        wake()
        waking = true
        mood = .wow
        hop(0.07)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { [weak self] in
            guard let self, waking else { return }
            mood = usual
            gaze(at: convert(NSPoint(x: bounds.width * 3, y: bounds.width * 2), to: nil), over: 0.22)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
                guard let self, waking else { return }
                waking = false
                look(at: nil)
            }
        }
    }
    /// Awake, without the act.
    private func wake() {
        if waking { waking = false; mood = usual }
        stirred = Self.now
        guard dozing else { return }
        dozing = false
        mood = usual
        layer?.removeAnimation(forKey: "breath"); breathe()
        settle(for: Self.drowsy)
    }

    /// A soft white edge, for standing on colors close to Pip's own.
    var rim = false {
        didSet {
            guard rim != oldValue, let layer else { return }
            layer.shadowColor = .white
            layer.shadowOffset = .zero
            layer.shadowRadius = 1.5
            layer.shadowOpacity = rim ? 0.9 : 0
        }
    }

    // MARK: Being touched

    override func hitTest(_ point: NSPoint) -> NSView? { onTap == nil ? nil : super.hitTest(point) }
    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func accessibilityPerformPress() -> Bool { guard let onTap else { return false }; onTap(); return true }

    private var from: NSPoint?, usual = Mood.happy
    private(set) var held = false
    private var at = CGPoint.zero, speed = CGPoint.zero, goal = CGPoint.zero
    /// How far round Pip is tipped, and how fast that changes.
    private var tip: CGFloat = 0, spin: CGFloat = 0
    private var link: CADisplayLink?, last: CFTimeInterval?

    override func mouseDown(with event: NSEvent) {
        tick()
        wake()
        from = NSPoint(x: event.locationInWindow.x - at.x, y: event.locationInWindow.y - at.y)
        if link == nil { layer?.removeAnimation(forKey: "breath"); layer?.removeAnimation(forKey: "hop"); spring(to: pose(1.05, 0.93, about: 0)) }
    }
    override func mouseDragged(with event: NSEvent) {
        guard let from else { return }
        let d = CGPoint(x: event.locationInWindow.x - from.x, y: event.locationInWindow.y - from.y)
        if !held {
            guard hypot(d.x, d.y) > 4 else { return }
            pickUp()
        }
        drag(to: d)
        look(at: event.locationInWindow)
    }
    override func mouseUp(with event: NSEvent) {
        from = nil
        if held { return letGo() }
        spring(to: CATransform3DIdentity)
        // Away from the side you tapped.
        let off = max(-1, min(1, (convert(event.locationInWindow, from: nil).x - bounds.midX) / (bounds.width * Self.dot / 2)))
        if event.clickCount % 3 == 0 { lap() } else { rock(off > 0 ? -0.2 - 0.2 * off : 0.2 - 0.2 * off) }
        onTap?()
    }

    func pickUp() {
        held = true
        if link == nil { usual = mood }
        mood = .wow
        Touch.feel(.lift)
        layer?.removeAnimation(forKey: "spring")
        // In front of everything else on the page while it is away.
        layer?.zPosition = 100; superview?.layer?.zPosition = 100
        start()
    }
    /// Pip comes along easily at first, then holds on to its place more and more.
    func drag(to d: CGPoint) {
        let far = hypot(d.x, d.y), give = 230 / (230 + far)
        goal = CGPoint(x: d.x * give, y: d.y * give)
    }
    func letGo() {
        held = false
        goal = .zero
        mood = .cheer
        Touch.feel(.notch)
        start()
        guard Feel.on else { return rest() }
    }

    private func start() {
        guard link == nil, window != nil else { return }
        layer?.removeAnimation(forKey: "breath")
        last = nil
        link = displayLink(target: self, selector: #selector(tock))
        link?.add(to: .main, forMode: .common)
    }
    @objc private func tock(_ link: CADisplayLink) {
        let dt = last.map { link.targetTimestamp - $0 } ?? link.duration
        last = link.targetTimestamp
        step(CGFloat(max(0, min(dt, 1 / 30))))
    }
    /// One moment of being pulled about. The tests call this too.
    func step(_ dt: CGFloat) {
        // Firm in the hand, loose and springy on the way home.
        let k: CGFloat = held ? 900 : 170, c: CGFloat = held ? 42 : 10, n = max(1, Int((dt * 240).rounded(.up))), h = dt / CGFloat(n)
        for _ in 0..<n {
            speed.x += ((goal.x - at.x) * k - speed.x * c) * h
            speed.y += ((goal.y - at.y) * k - speed.y * c) * h
            at.x += speed.x * h; at.y += speed.y * h
            // Heavy at the bottom: moving tips Pip over, and the weight brings twelve back to the top, a few times too far.
            spin += ((max(-0.6, min(0.6, -speed.x * 0.0006)) - tip) * 210 - spin * (held ? 16 : 4.6)) * h
            tip += spin * h
        }
        let fast = hypot(speed.x, speed.y)
        if !held, fast < 6, hypot(at.x, at.y) < 0.4, abs(tip) < 0.006, abs(spin) < 0.08 { return rest() }
        let much = min(0.2, fast / 5200), way = atan2(speed.y, speed.x), x = bounds.width / 2, y = bounds.width * Self.middle
        let up = min(1, hypot(at.x, at.y) / 46), near = 1 + 0.07 * up // off the page is closer to you
        // On the page a round thing rolls as it tips.
        var t = CATransform3DMakeTranslation(x + at.x - tip * bounds.width * Self.dot / 2 * (1 - up), y + at.y, 0)
        t = CATransform3DRotate(t, way, 0, 0, 1)
        t = CATransform3DScale(t, (1 + much) * near, (1 - much * 0.75) * near, 1)
        t = CATransform3DRotate(t, -way + tip, 0, 0, 1)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        layer?.transform = CATransform3DTranslate(t, -x, -y, 0)
        CATransaction.commit()
        cast(up: up)
    }
    private func rest() {
        link?.invalidate(); link = nil
        (at, speed, goal, tip, spin) = (.zero, .zero, .zero, 0, 0)
        layer?.transform = CATransform3DIdentity
        layer?.zPosition = 0; superview?.layer?.zPosition = 0
        cast()
        mood = usual
        look(at: nil)
        breathe()
    }
    var resting: Bool { link == nil && !held }

    // MARK: Moving

    private static var still: Bool { !Feel.on }

    /// Stretched about a point on the dot's middle line, and lifted.
    private func pose(_ wide: CGFloat, _ tall: CGFloat, lift: CGFloat = 0, about y: CGFloat) -> CATransform3D {
        let x = bounds.width / 2
        var t = CATransform3DMakeTranslation(x, y + lift, 0)
        t = CATransform3DScale(t, wide, tall, 1)
        return CATransform3DTranslate(t, -x, -y, 0)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        stopLooking()
        ground?.isHidden = window?.isOpaque == false // carried through the air there is no page to stand on
        if window != nil { startLooking(); breathe(); blink(); stirred = Self.now; settle(for: Self.drowsy) } else { link?.invalidate(); link = nil; nap?.invalidate(); nap = nil }
    }

    /// Drops in from above the window and lands softly.
    func fall(from height: CGFloat) {
        guard let layer, !Self.still else { return }
        let a = CAKeyframeAnimation(keyPath: "transform")
        a.values = [pose(0.94, 1.08, lift: height, about: 0), pose(0.94, 1.08, about: 0), pose(1.16, 0.80, about: 0), pose(0.97, 1.04, lift: height * 0.09, about: 0), pose(1.05, 0.95, about: 0), pose(1, 1, about: 0)]
        a.keyTimes = [0, 0.42, 0.52, 0.72, 0.88, 1]
        a.timingFunctions = [.init(controlPoints: 0.5, 0, 0.9, 0.6), .init(name: .easeOut), .init(name: .easeOut), .init(name: .easeIn), .init(name: .easeInEaseOut)]
        a.duration = 0.95
        breathe(after: a.duration)
        skip(a.duration, a.keyTimes!, [1.8, 0, 0, 0.3, 0, 0])
        layer.add(a, forKey: "hop")
    }
    static let landing = 0.42
    /// Up from small, with a bounce, as a window opens.
    func pop() {
        guard let layer, !Self.still else { return }
        let a = CASpringAnimation(keyPath: "transform")
        a.fromValue = pose(0.55, 0.55, about: 0); a.toValue = CATransform3DIdentity
        a.stiffness = 300; a.damping = 15; a.mass = 1
        a.duration = min(a.settlingDuration, 0.8)
        breathe(after: a.duration)
        skip(0.3, [0, 1], [1.8, 0])
        layer.add(a, forKey: "hop")
    }

    /// The screen does this by itself, at a low rate, so it costs the app nothing. The small one on the timer keeps still.
    private func breathe(after delay: Double = 0) {
        guard breathes, let layer, !Self.still else { return }
        let a = CABasicAnimation(keyPath: "transform"), y = bounds.width * Self.middle
        a.fromValue = pose(1, 1, about: y)
        a.toValue = pose(1.035, 1.035, about: y)
        a.duration = mood == .rest ? 2.6 : 1.7
        a.autoreverses = true
        a.repeatCount = .infinity
        a.timingFunction = .init(name: .easeInEaseOut)
        a.beginTime = CACurrentMediaTime() + delay
        a.preferredFrameRateRange = .init(minimum: 15, maximum: 30, preferred: 30)
        layer.add(a, forKey: "breath")
    }

    /// Turned by `turn` about the dot's middle, having rolled `far` and gone up by `lift`.
    private func turned(_ turn: CGFloat, far: CGFloat = 0, lift: CGFloat = 0) -> CATransform3D {
        let x = bounds.width / 2, y = bounds.width * Self.middle
        return CATransform3DTranslate(CATransform3DRotate(CATransform3DMakeTranslation(x + far, y + lift, 0), turn, 0, 0, 1), -x, -y, 0)
    }
    /// Where a push has rocked to after a while: over, back a little too far, and so on until level.
    static func sway(_ push: CGFloat, at t: Double) -> CGFloat { push * 1.35 * CGFloat(exp(-3.4 * t) * sin(t * 2 * .pi * 1.7)) }
    static let swaying = 1.5

    /// Pushed over and back up again. A push above zero goes to the right.
    func rock(_ push: CGFloat, after delay: Double = 0) {
        guard let layer, !Self.still else { return }
        let n = 60, r = bounds.width * Self.dot / 2, turns = (0...n).map { i in i == n ? 0 : Self.sway(push, at: Self.swaying * Double(i) / Double(n)) }
        let a = CAKeyframeAnimation(keyPath: "transform"), b = CAKeyframeAnimation(keyPath: "position.x")
        a.values = turns.map { turned(-$0, far: $0 * r) }
        b.values = turns.map { $0 * r }; b.isAdditive = true
        for x in [a, b] { x.duration = Self.swaying; x.beginTime = CACurrentMediaTime() + delay }
        breathe(after: delay + Self.swaying)
        layer.add(a, forKey: "rock"); ground?.add(b, forKey: "rock")
    }

    /// Once round, like a hand going round the clock, with twelve back on top. Only for something finished.
    func lap() {
        guard let layer, !Self.still else { return }
        let n = 72, a = CAKeyframeAnimation(keyPath: "transform"), seconds = 1.25, up = bounds.width * 0.16
        a.values = (0...n).map { i -> CATransform3D in
            let t = Double(i) / Double(n) * seconds
            if i == n { return CATransform3DIdentity }
            if t < 0.16 { return turned(0.16 * CGFloat(sin(t / 0.16 * .pi / 2))) } // a little back first
            if t < 0.70 {
                let k = (t - 0.16) / 0.54, s = CGFloat(k * k * (3 - 2 * k))
                return turned(0.16 - s * (2 * .pi + 0.32), lift: up * CGFloat(4 * k * (1 - k)))
            }
            let k = t - 0.70 // past twelve, and back to it
            return turned(-0.16 * CGFloat(exp(-6 * k) * cos(k * 2 * .pi * 2.2)))
        }
        a.duration = seconds
        layer.removeAnimation(forKey: "rock")
        breathe(after: seconds)
        skip(seconds, [0, 0.128, 0.344, 0.56, 1], [0, 0, 1, 0, 0])
        layer.add(a, forKey: "hop")
    }

    /// One soft hop, under half a second, and only when something happens.
    func hop(_ height: CGFloat = 0.12) {
        guard let layer, !Self.still else { return }
        let a = CAKeyframeAnimation(keyPath: "transform"), up = bounds.width * height
        a.values = [pose(1, 1, about: 0), pose(1.07, 0.92, about: 0), pose(0.96, 1.05, lift: up, about: 0), pose(1.06, 0.94, about: 0), pose(1, 1, about: 0)]
        a.keyTimes = [0, 0.18, 0.5, 0.8, 1]
        a.timingFunctions = (0..<4).map { _ in .init(name: .easeInEaseOut) }
        a.duration = 0.46
        breathe(after: a.duration)
        skip(a.duration, a.keyTimes!, [0, 0, 1, 0, 0])
        layer.add(a, forKey: "hop")
    }
}

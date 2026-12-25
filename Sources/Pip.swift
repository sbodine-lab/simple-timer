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

enum Pip {
    /// The colors to pick from. Gold has to be earned.
    enum Tone: String, CaseIterable {
        case coral, rose, butter, mint, forest, sky, lilac, night, cocoa
        var color: NSColor {
            switch self {
            case .coral: return NSColor(srgbRed: 1, green: 0.30, blue: 0.38, alpha: 1)
            case .sky: return NSColor(srgbRed: 0.36, green: 0.62, blue: 0.98, alpha: 1)
            case .mint: return NSColor(srgbRed: 0.27, green: 0.79, blue: 0.66, alpha: 1)
            case .lilac: return NSColor(srgbRed: 0.69, green: 0.52, blue: 0.97, alpha: 1)
            case .night: return NSColor(srgbRed: 0.28, green: 0.32, blue: 0.56, alpha: 1)
            case .rose: return NSColor(srgbRed: 0.98, green: 0.62, blue: 0.72, alpha: 1)
            case .butter: return NSColor(srgbRed: 0.98, green: 0.80, blue: 0.38, alpha: 1)
            case .forest: return NSColor(srgbRed: 0.20, green: 0.50, blue: 0.38, alpha: 1)
            case .cocoa: return NSColor(srgbRed: 0.55, green: 0.38, blue: 0.30, alpha: 1)
            }
        }
        var mark: [String] { self == .coral ? [] : ["tone-" + rawValue] }
        init?(mark: String) { guard mark.hasPrefix("tone-") else { return nil }; self.init(rawValue: String(mark.dropFirst(5))) }
    }
    /// The parts that move on their own, from back to front. `ball` is the skin with the front of what is on his back,
    /// and then what goes all the way round it.
    /// `pin` is what hangs in front of it, and `friend` stands next to him on the floor.
    enum Part: CaseIterable { case back, ball, eyes, pin, hat, face, friend }
    private static let round: Set = ["scarf", "pearls", "stetho"]
    /// These hang in front, on a ribbon or a collar as wide as he is.
    static let wide: Set = ["medal", "tie", "bandana"]
    /// The pictures that make up a part.
    static func layers(_ mood: Mood, _ wearing: [String], _ part: Part) -> [String] {
        if part == .eyes { return ["eyes-" + mood.rawValue] }
        let on = wearing.compactMap(Gift.of)
        func all(_ spot: Gift.Spot, _ take: (Gift) -> Bool = { _ in true }) -> [String] { on.filter { $0.spot == spot && take($0) }.map { "wear-" + $0.id } }
        switch part {
        case .back: return all(.back)
        case .ball: return [skin(wearing)] + on.flatMap(\.front) + all(.neck) { round.contains($0.id) }
        case .pin: return all(.neck) { !round.contains($0.id) }
        case .hat: return all(.head)
        case .face: return all(.face)
        case .friend: return all(.side)
        case .eyes: return []
        }
    }
    private static func skin(_ wearing: [String]) -> String {
        if let g = wearing.lazy.compactMap(Gift.of).first(where: { $0.spot == .skin }) { return g == .gold ? "gold-body" : "ball-\(g.id)-body" }
        return (wearing.first { $0.hasPrefix("tone-") } ?? "pip") + "-body"
    }
    /// The glass of a space helmet goes over his eyes and whatever is on them. Every other hat goes under.
    static func over(_ wearing: [String]) -> Bool { wearing.contains("helmet") }

    /// Through dark glasses his eyes would be two gray spots, so they are drawn on the glass.
    static func shines(_ wearing: [String]) -> Bool { wearing.contains("shades") }

    /// Pip whole, for where nothing moves.
    static func picture(_ mood: Mood, _ wearing: [String]) -> NSImage {
        var parts: [Part] = [.back, .ball, .eyes, .pin, .hat, .face, .friend]
        if over(wearing) { parts.swapAt(4, 5) }
        if shines(wearing) { parts.removeAll { $0 == .eyes }; parts.insert(.eyes, at: parts.firstIndex(of: .face)! + 1) }
        guard let i = Icon.cut(parts.flatMap { layers(mood, wearing, $0) }, 640) else { return NSImage(size: NSSize(width: 640, height: 640)) }
        return NSImage(cgImage: i, size: NSSize(width: 640, height: 640))
    }

    /// Something that stands above the ball, so there has to be room for it.
    static func hat(_ wearing: [String]) -> Bool { wearing.contains(where: tall) }
    private static var heights: [String: Bool] = [:]
    /// Measured from the picture itself: whether anything is in the part that is left out without a hat.
    private static func tall(_ id: String) -> Bool {
        if let t = heights[id] { return t }
        guard let g = Gift.of(id), g.spot != .skin else { return false }
        let n = 64, top = n * 122 / 640
        var alpha = [UInt8](repeating: 0, count: n * n)
        if let i = Icon.cut(["wear-" + id], n) {
            CGContext(data: &alpha, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n, space: CGColorSpaceCreateDeviceGray(),
                      bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)?.draw(i, in: CGRect(x: 0, y: 0, width: n, height: n))
        }
        let t = alpha[0..<(n * top)].contains { $0 > 60 }
        heights[id] = t
        return t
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
    /// Everything that hops, rocks and rolls. His friend stands beside it and stays on the floor.
    let ball = CALayer()
    private let parts = Dictionary(uniqueKeysWithValues: Pip.Part.allCases.map { ($0, CALayer()) })
    private var eyes: CALayer { parts[.eyes]! }
    var friend: CALayer { parts[.friend]! }
    var nature: Nature { Nature.of(wearing) }

    /// With `tall` there is always room for a hat, for a place where he tries things on.
    init(_ mood: Mood, _ wearing: [String], side: CGFloat? = nil, tall: Bool = false, onTap: (() -> Void)? = nil) {
        self.mood = mood; self.wearing = wearing; self.onTap = onTap
        breathes = side != nil
        // Without something on its head, the air above the dot is left out.
        let width = side ?? 10
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: width * (tall || Pip.hat(wearing) ? PipView.shape : PipView.bare)))
        wantsLayer = true
        if let side {
            widthAnchor.constraint(equalToConstant: side).isActive = true
            heightAnchor.constraint(equalToConstant: frame.height).isActive = true
        }
        ball.anchorPoint = .zero
        for p in Pip.Part.allCases where p != .friend { ball.addSublayer(parts[p]!) }
        layer!.addSublayer(ball); layer!.addSublayer(friend)
        dress()
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("Pip")
    }
    required init?(coder: NSCoder) { fatalError() }
    deinit { stopLooking(); nap?.invalidate(); ground?.removeFromSuperlayer() }

    // MARK: Standing on the page

    /// Pip's shadow. It lies on the page beside Pip, not inside, so it stays down when Pip goes up.
    private(set) var ground: CALayer?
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
    override var alphaValue: CGFloat { didSet { cast() } }
    override func setFrameOrigin(_ p: NSPoint) { super.setFrameOrigin(p); cast() }
    override func setFrameSize(_ s: NSSize) { let was = bounds.width; super.setFrameSize(s); if was != s.width { dress() }; cast() }
    /// `up` is how far off the page: 0 standing, 1 in your hand. Higher up it is wider, paler and further away.
    private func cast(up: CGFloat = 0) {
        guard let ground, let page = superview else { return }
        let w = bounds.width, foot = page.isFlipped ? frame.maxY : frame.minY, down: CGFloat = page.isFlipped ? 1 : -1
        CATransaction.begin(); CATransaction.setDisableActions(true)
        ground.bounds = CGRect(x: 0, y: 0, width: w * (0.60 + 0.16 * up), height: w * (0.13 + 0.05 * up))
        ground.position = CGPoint(x: frame.midX + at.x, y: foot + down * (w * 0.012 - at.y + 9 * up))
        ground.opacity = Float((1 - 0.45 * up) * alphaValue)
        CATransaction.commit()
    }
    /// The pictures are square with air around them. As parts of the width: the height with room for a hat,
    /// how wide the dot itself is, and how high up its middle sits.
    static let shape: CGFloat = 0.95, bare: CGFloat = 0.76, dot: CGFloat = 0.69, middle: CGFloat = 0.36
    /// Where the eyes are in the picture, from the bottom.
    private static let gaze: CGFloat = 0.384

    /// Where his friend stands, for turning about its own foot.
    private static let foot = CGPoint(x: 0.88, y: 0.06)

    private var place: NSRect { place(mood.pose) }
    private func place(_ pose: (wide: CGFloat, tall: CGFloat)) -> NSRect {
        let side = bounds.width
        return NSRect(x: side * (1 - pose.wide) / 2, y: -side * 0.045 * pose.tall, width: side * pose.wide, height: side * pose.tall)
    }
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {}

    private func dress() {
        guard bounds.width > 0 else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        // One size for all moods, so a change of mood finds its pictures ready.
        let dots = Int((bounds.width * 2.1).rounded(.up))
        ball.bounds = bounds
        for (part, l) in parts {
            let names = Pip.layers(mood, wearing, part), r = part == .friend ? place((1, 1)) : place
            let hold = part == .hat ? CGPoint(x: 0.5, y: 0.8) : part == .friend ? Self.foot : CGPoint(x: 0.5, y: Self.gaze)
            l.contents = names.isEmpty ? nil : Icon.cut(names, dots)
            l.bounds = CGRect(origin: .zero, size: r.size)
            l.anchorPoint = hold
            l.position = CGPoint(x: r.minX + r.width * hold.x, y: r.minY + r.height * hold.y)
        }
        parts[.hat]!.zPosition = Pip.over(wearing) ? 1 : 0
        parts[.eyes]!.zPosition = Pip.shines(wearing) ? 0.5 : 0
        CATransaction.commit()
        blink()
    }

    // MARK: Looking around

    /// Shut or glad eyes are already as small as they get.
    private var open: Bool { [.happy, .work, .wait, .wow].contains(mood) }
    private func blink() {
        eyes.removeAnimation(forKey: "blink")
        guard breathes, open, window != nil, Feel.on else { return }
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
    /// Something on the same page he keeps an eye on while the pointer is away.
    weak var interest: NSView? { didSet { look(at: nil) } }
    /// The eyes slide a little towards something in the window.
    func look(at p: NSPoint?) {
        guard breathes, !waking, open || p == nil else { return }
        gaze(at: p ?? (open ? interest : nil).flatMap { v in v.window == nil ? nil : v.convert(NSPoint(x: v.bounds.midX, y: v.bounds.midY), to: nil) }, over: 0.18)
    }
    private func gaze(at p: NSPoint?, over seconds: Double) {
        let r = place, home = CGPoint(x: r.midX, y: r.minY + r.height * Self.gaze)
        var to = home
        if let p {
            let q = convert(p, from: nil), dx = q.x - home.x, dy = q.y - home.y, far = hypot(dx, dy), much = min(1, far / 170) * bounds.width * (Pip.shines(wearing) ? 0.4 : 1) // never over the rim of his glasses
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
        ball.removeAnimation(forKey: "breath"); breathe()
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
        ball.removeAnimation(forKey: "breath"); breathe()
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

    /// How much he gives under a finger: a marble hardly.
    private var give: CGFloat { min(1.3, 0.4 + 0.6 * nature.soft) }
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
        if link == nil { ball.removeAnimation(forKey: "breath"); ball.removeAnimation(forKey: "hop"); ball.spring(to: pose(1 + 0.05 * give, 1 - 0.07 * give, about: 0)) }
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
        ball.spring(to: CATransform3DIdentity)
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
        ball.removeAnimation(forKey: "spring")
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
        ball.removeAnimation(forKey: "breath")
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
        ball.transform = CATransform3DTranslate(t, -x, -y, 0)
        CATransaction.commit()
        cast(up: up)
    }
    private func rest() {
        link?.invalidate(); link = nil
        (at, speed, goal, tip, spin) = (.zero, .zero, .zero, 0, 0)
        ball.transform = CATransform3DIdentity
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
        if window != nil { startLooking(); breathe(); blink(); if interest != nil { look(at: nil) }; stirred = Self.now; settle(for: Self.drowsy) } else { link?.invalidate(); link = nil; nap?.invalidate(); nap = nil }
    }

    /// The screen does this by itself, at a low rate, so it costs the app nothing. The small one on the timer keeps still.
    func breathe(after delay: Double = 0) {
        guard breathes, !Self.still else { return }
        let a = CABasicAnimation(keyPath: "transform"), y = bounds.width * Self.middle
        a.fromValue = pose(1, 1, about: y)
        a.toValue = pose(1.035, 1.035, about: y)
        a.duration = mood == .rest ? 2.6 : 1.7
        a.autoreverses = true
        a.repeatCount = .infinity
        a.timingFunction = .init(name: .easeInEaseOut)
        a.beginTime = CACurrentMediaTime() + delay
        a.preferredFrameRateRange = .init(minimum: 15, maximum: 30, preferred: 30)
        ball.add(a, forKey: "breath")
    }

    /// Plays a move: many moments one after the other, for every part that has something to do in it.
    private func play(_ m: Motion, as key: String, after delay: Double = 0) {
        guard !Self.still, bounds.width > 0 else { return }
        let n = max(2, Int((m.seconds * 60).rounded(.up))), all = (0...n).map { m.at(m.seconds * Double($0) / Double(n)) }, w = bounds.width
        func add(_ l: CALayer?, _ path: String, _ values: [Any], adds: Bool = false) {
            guard let l else { return }
            let a = CAKeyframeAnimation(keyPath: path)
            a.values = values; a.duration = m.seconds; a.isAdditive = adds
            if delay > 0 { a.beginTime = CACurrentMediaTime() + delay }
            l.add(a, forKey: key + (l === ball ? "" : " " + path))
        }
        ball.removeAnimation(forKey: "rock"); ball.removeAnimation(forKey: "hop"); ball.removeAnimation(forKey: "spring")
        breathe(after: delay + m.seconds)
        add(ball, "transform", all.map { p in
            let x = w / 2, y = w * Self.middle
            var t = CATransform3DMakeTranslation(x + p.x * w, p.up * w, 0)
            t = CATransform3DScale(t, p.wide, p.tall, 1)
            t = CATransform3DTranslate(t, 0, y, 0)
            return CATransform3DTranslate(CATransform3DRotate(t, -p.turn, 0, 0, 1), -x, -y, 0)
        })
        // Off the page the shadow is smaller and paler.
        add(ground, "position.x", all.map { $0.x * w }, adds: true)
        let base = Double(ground?.opacity ?? 1)
        add(ground, "opacity", all.map { base * (1 - 0.55 * Double(min(1.7, $0.up / 0.14))) })
        add(ground, "transform.scale", all.map { 1 - 0.28 * min(1.7, $0.up / 0.14) })
        // Round an upright axis: what is on the front goes round the side, and is back when it is due.
        // Glasses and ribbons reach all the way across, so with those on nothing goes further than still fits on him.
        let glasses = parts[.face]!.contents != nil, ribbon = wearing.contains(where: Pip.wide.contains)
        func round(_ far: CGFloat, _ p: Pose, _ extra: CGPoint, _ across: Bool) -> CATransform3D {
            let side = sin(p.spin), front = max(0, cos(p.spin)), go = across ? (side < 0 ? -1 : 1) * (1 - front) * Self.dot / 2 : side * far
            return CATransform3DScale(CATransform3DMakeTranslation((go + extra.x) * w, extra.y * w, 0), max(0.001, front), 1, 1)
        }
        if all.contains(where: { $0.spin != 0 || $0.eyes != .zero }) {
            add(eyes, "transform", all.map { round(0.32, $0, $0.eyes, glasses) })
            add(parts[.face], "transform", all.map { round(0.32, $0, $0.eyes, glasses) })
        }
        if all.contains(where: { $0.spin != 0 }) { add(parts[.pin], "transform", all.map { round(0.26, $0, .zero, ribbon) }) }
        if all.contains(where: { $0.hat != .zero || $0.flip != 0 }) {
            add(parts[.hat], "transform", all.map { CATransform3DRotate(CATransform3DMakeTranslation($0.hat.x * w, $0.hat.y * w, 0), -$0.flip, 0, 0, 1) })
        }
        if all.contains(where: { $0.wink }), let wink = Icon.cut(["eyes-wink"], Int((w * 2.1).rounded(.up))), let usual = eyes.contents {
            add(eyes, "contents", all.map { $0.wink ? wink : usual as! CGImage })
        }
        guard friend.contents != nil else { return }
        let who = Friend.of(wearing)
        if all.contains(where: { $0.with != 0 }) {
            add(friend, "transform", all.map { p in
                switch who {
                case .hops: CATransform3DMakeTranslation(0, p.with * w, 0)
                case .floats: CATransform3DMakeRotation(-p.with * 1.1, 0, 0, 1)
                case .stands: CATransform3DMakeTranslation(0, p.with * 0.22 * w, 0)
                }
            })
        }
    }

    /// Pushed over and back up again. A push above zero goes to the right.
    func rock(_ push: CGFloat, after delay: Double = 0) { play(.rock(push, nature), as: "rock", after: delay) }
    /// Where a push has rocked to after a while: over, back a little too far, and so on until level.
    static func sway(_ push: CGFloat, at t: Double, _ n: Nature = Nature()) -> CGFloat { push * 1.35 * CGFloat(exp(-3.4 * t / n.weight.squareRoot()) * sin(t * 2 * .pi * 1.7 / n.weight.squareRoot())) }
    static let swaying = 1.5

    /// One soft hop, under half a second, and only when something happens. Some balls bounce once more.
    func hop(_ height: CGFloat = 0.12) { play(.hop(height, nature), as: "hop") }
    /// Once round, like a hand going round the clock, with twelve back on top. Only for something finished.
    func lap() { play(.lap(nature), as: "hop") }
    /// Drops in from above the window and lands softly.
    func fall(from height: CGFloat) { play(.fall(height / max(1, bounds.width), nature), as: "hop") }
    static let landing = 0.42

    /// A session is over.
    func finish(_ f: Finish) {
        switch f {
        case .hop: hop(0.14)
        case .lap: lap()
        case .small(let m): play(m.motion(nature, hat: Move.loose(wearing)), as: "hop")
        }
    }

    /// Something new arrives on him: from above for a hat, from nearby for the rest.
    func putOn(_ g: Gift) {
        guard Feel.on else { return }
        let part: Pip.Part = switch g.spot { case .head: .hat; case .face: .face; case .back: .back; case .side: .friend; case .skin: .ball; case .neck: .pin }
        let l = parts[part]!, w = bounds.width, a = CASpringAnimation(keyPath: "transform")
        guard part != .ball, l.contents != nil else { return }
        let far = CATransform3DMakeTranslation(0, part == .hat ? w * 0.13 : 0, 0)
        a.fromValue = CATransform3DScale(far, part == .hat ? 1.05 : 1.25, part == .hat ? 1.05 : 1.25, 1); a.toValue = CATransform3DIdentity
        a.stiffness = 330; a.damping = 17; a.mass = 1; a.duration = min(a.settlingDuration, 0.7)
        let f = CABasicAnimation(keyPath: "opacity"); f.fromValue = 0; f.duration = 0.1
        l.add(a, forKey: "on"); l.add(f, forKey: "on fade")
    }

    /// Up from small, with a bounce, as a window opens.
    func pop() {
        guard !Self.still else { return }
        func grow(_ from: CATransform3D) -> CASpringAnimation {
            let a = CASpringAnimation(keyPath: "transform")
            a.fromValue = from; a.toValue = CATransform3DIdentity
            a.stiffness = 300; a.damping = 15; a.mass = 1
            a.duration = min(a.settlingDuration, 0.8)
            return a
        }
        let a = grow(pose(0.55, 0.55, about: 0))
        breathe(after: a.duration)
        ball.add(a, forKey: "hop")
        friend.add(grow(CATransform3DMakeScale(0.55, 0.55, 1)), forKey: "hop")
        if let ground {
            for (path, from) in [("opacity", 0.0), ("transform.scale", 0.5)] {
                let b = CABasicAnimation(keyPath: path); b.fromValue = from; b.duration = 0.3; b.timingFunction = .init(name: .easeOut)
                ground.add(b, forKey: "pop " + path)
            }
        }
    }
}

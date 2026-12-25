import AppKit

/// Somewhere you were: an app, and the page when it was a browser. Kept in memory only, never written down.
struct Spot {
    var app: NSRunningApplication, address: String?, place: Focus.Place

    /// The app was quit. The checks can say so themselves.
    var gone: Bool { Self.quit(app) }
    static var quit: (NSRunningApplication) -> Bool = { $0.isTerminated }

    /// Brings it back to the front, on the same tab if that is still open.
    func open() {
        guard !gone, let home = app.bundleURL, home.pathExtension == "app" else { return } // the checks stand in for an app, and must not start themselves
        func front() {
            let c = NSWorkspace.OpenConfiguration()
            c.activates = true
            NSWorkspace.shared.openApplication(at: home, configuration: c)
        }
        guard let address, let browser = Browser.of(app), let url = URL(string: address) else { return front() }
        let pid = app.processIdentifier
        DispatchQueue.global(qos: .userInitiated).async {
            let there = browser.choose(address, pid)
            DispatchQueue.main.async {
                if there { return front() }
                // The tab went somewhere else or was closed, so the page comes back in a new one.
                let c = NSWorkspace.OpenConfiguration()
                c.activates = true
                NSWorkspace.shared.open([url], withApplicationAt: home, configuration: c)
            }
        }
    }
}

/// The pointer, and whether a hand is on it. Moving it needs no permission, and neither does noticing that you do.
/// Nothing here can click, type or close anything.
protocol Hands: AnyObject {
    var place: NSPoint { get }
    func put(_ p: NSPoint)
    /// Seconds since the mouse was last moved by you. Pip moving the pointer does not count.
    var moved: Double { get }
    /// Seconds since you last pressed a key, clicked or scrolled.
    var pressed: Double { get }
    /// A button is down, so something may be on its way somewhere.
    var holding: Bool { get }
}

final class RealHands: Hands {
    private func ago(_ kinds: [CGEventType]) -> Double { kinds.map { CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: $0) }.min()! }
    var place: NSPoint { NSEvent.mouseLocation }
    /// Every button there is, and Shift or Command by itself: that is a hand as well.
    static let moves: [CGEventType] = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
    static let presses: [CGEventType] = [.keyDown, .flagsChanged, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]
    var moved: Double { ago(Self.moves) }
    var pressed: Double { ago(Self.presses) }
    var holding: Bool { NSEvent.pressedMouseButtons != 0 }
    func put(_ p: NSPoint) {
        // The checks have no bundle, so they can never touch the real pointer.
        guard Bundle.main.bundleIdentifier != nil, let top = NSScreen.screens.first?.frame.maxY, NSScreen.screens.contains(where: { NSMouseInRect(p, $0.frame, false) }) else { return }
        CGWarpMouseCursorPosition(CGPoint(x: p.x, y: top - p.y))
        CGAssociateMouseAndMouseCursorPosition(1) // or the mouse would be dead for a moment
    }
}

/// Pip comes out of the timer, takes hold of the pointer and carries it to where you were working.
/// Touch the mouse or any key and Pip lets go.
final class Carrier {
    /// `look` is how Pip feels about where you were.
    struct Words { var title: String, reason: String, look = Mood.doubt }
    /// `wait` is for a quiet moment, `reach` on the way to the pointer, `carry` with it in hand.
    enum Step { case none, wait, reach, carry, tell, leave }
    /// Whether this is the moment, asked again until it is: never any more, not yet, or once your hands have been still for so many seconds.
    enum Moment: Equatable { case never, soon, still(Double) }
    /// A pause in typing is not the end of it.
    static let pause = 1.5

    private unowned let app: AppDelegate
    var hands: Hands = RealHands()
    private(set) var panel: NSPanel?
    private(set) var step = Step.none
    private var stage: NSView?, bubble: NSView?, pip: PipView?, link: CADisplayLink?, last: CFTimeInterval?, clock: Timer?
    private var x = Spring(0), y = Spring(0), grow = Spring(1), lean = Spring(0, pull: 14)
    private var since = 0.0, touches = 0, takes = true
    private var patience = 0.0, ready: () -> Moment = { .never }
    /// The checks have their own clock for the waiting.
    var now: () -> Double = { ProcessInfo.processInfo.systemUptime }
    private var home = NSRect.zero, target: () -> NSRect? = { nil }, open: () -> Void = {}, made: (() -> Void)?
    private static let size = NSSize(width: 280, height: 252)
    /// Where the tip of the pointer is while Pip holds it: just over the head.
    static let grip = NSPoint(x: 136, y: 236)
    private static let middle = NSPoint(x: 140, y: 186)

    init(app: AppDelegate) { self.app = app }
    private static var still: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion || !Stage.moves }
    private static var now: Double { ProcessInfo.processInfo.systemUptime }

    /// `takes` is whether Pip may have the pointer. `target` is asked again on the way, because the window may only be coming up.
    /// Until it starts, `when` is asked whether it still should. It is dropped after `patience` seconds without a good moment.
    func show(_ words: Words, from home: NSRect, takes: Bool, patience: Double = 60, when ready: @escaping () -> Moment = { .still(Carrier.pause) },
              target: @escaping () -> NSRect?, forWork: (() -> Void)? = nil, open: @escaping () -> Void) {
        gone()
        self.home = home; self.takes = takes; self.target = target; self.open = open; self.patience = patience; self.ready = ready
        made = { [weak self] in self?.build(words, forWork) }
        since = now()
        step = .wait
        // In every mode, or an open menu would hold it up.
        let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in self?.quiet() }
        RunLoop.main.add(t, forMode: .common)
        clock = t
        quiet()
    }
    /// Everything there is to go by, for one look. On a call Pip gives up, because what comes after it is not the moment any more.
    static func moment(_ asked: Moment, call: Bool?, holding: Bool, pressed: Double, moved: Double, waited: Double, patience: Double) -> Moment {
        if asked == .never || call == true || waited > patience { return .never }
        guard case .still(let s) = asked, call == false, !holding, pressed >= s, moved >= (s > pause ? s : min(s, 0.3)) else { return .soon }
        return .still(0)
    }
    /// One look at whether this is a good moment. Never in the middle of a word or a drag.
    func quiet() {
        guard step == .wait else { return }
        switch Self.moment(ready(), call: Calls.known, holding: hands.holding, pressed: hands.pressed, moved: hands.moved, waited: now() - since, patience: patience) {
        case .never: return gone()
        case .soon: return
        case .still: break
        }
        clock?.invalidate(); clock = nil
        made?(); made = nil
        guard let panel else { return }
        let start = NSPoint(x: home.midX - Self.middle.x, y: home.midY - Self.middle.y)
        let to = takes ? origin(hands.place) : origin(goal)
        x = Spring(start.x, to: to.x, pull: 13); y = Spring(start.y, to: to.y, pull: 13); grow = Spring(0.3, to: 1, pull: 15); lean = Spring(0, pull: 14)
        since = now(); touches = 0
        step = .reach
        if Self.still {
            open()
            let g = goal, o = origin(g)
            x = Spring(o.x); y = Spring(o.y); grow = Spring(1)
            if takes { hands.put(g) }
            tell()
        }
        place()
        panel.orderFrontRegardless()
        if !Self.still { run() }
    }

    private func origin(_ tip: NSPoint) -> NSPoint { NSPoint(x: tip.x - Self.grip.x, y: tip.y - Self.grip.y) }
    /// The middle of your work, with room for Pip and a few words underneath.
    private var goal: NSPoint {
        let from = hands.place, screens = NSScreen.screens
        let r = target() ?? (screens.first { NSMouseInRect(from, $0.frame, false) } ?? NSScreen.main)?.visibleFrame ?? home
        let mid = NSPoint(x: r.midX, y: r.midY + 40)
        guard let area = (screens.first { NSMouseInRect(mid, $0.frame, false) } ?? screens.first { $0.frame.intersects(r) } ?? NSScreen.main)?.visibleFrame else { return mid }
        return NSPoint(x: min(max(mid.x, area.minX + Self.grip.x), area.maxX - Self.size.width + Self.grip.x), y: min(max(mid.y, area.minY + Self.grip.y), area.maxY - 24))
    }

    private func build(_ words: Words, _ forWork: (() -> Void)?) {
        let p = NSPanel(contentRect: NSRect(origin: .zero, size: Self.size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false
        p.level = .statusBar; p.hidesOnDeactivate = false; p.isReleasedWhenClosed = false; p.animationBehavior = .none
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        let root = NSView(frame: NSRect(origin: .zero, size: Self.size)), box = NSView(frame: root.bounds)
        box.wantsLayer = true
        root.addSubview(box)
        p.contentView = root

        // Nothing on the head: that is where the pointer goes. And his friend stays home.
        let pip = PipView(words.look, app.game.wearing.filter { id in ![.head, .side].contains(Gift.of(id)?.spot) }, side: 108)
        pip.translatesAutoresizingMaskIntoConstraints = true
        pip.frame = NSRect(x: (Self.size.width - 108) / 2, y: 144, width: 108, height: 82)
        box.addSubview(pip)
        func text(_ s: String, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor) -> NSTextField {
            let l = NSTextField(wrappingLabelWithString: s)
            l.font = roundedFont(size, weight); l.textColor = color; l.alignment = .center; l.isSelectable = false
            l.maximumNumberOfLines = 4
            l.preferredMaxLayoutWidth = 216
            return l
        }
        let stack = NSStackView(views: [text(words.title, 17, .bold, .labelColor), text(words.reason, 13, .medium, .secondaryLabelColor)].filter { !$0.stringValue.isEmpty })
        stack.orientation = .vertical
        stack.spacing = 3
        if let forWork {
            stack.addArrangedSubview(BubbleButton("This is for work", filled: false) { [weak self] in self?.leave(); forWork() })
            stack.setCustomSpacing(6, after: stack.views[stack.views.count - 2])
        }
        stack.edgeInsets = NSEdgeInsets(top: 12, left: 0, bottom: forWork == nil ? 14 : 8, right: 0)
        stack.translatesAutoresizingMaskIntoConstraints = false
        let card = Card()
        card.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)
        box.addSubview(card)
        NSLayoutConstraint.activate([stack.topAnchor.constraint(equalTo: card.topAnchor), stack.bottomAnchor.constraint(equalTo: card.bottomAnchor),
                                     stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 18), stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18),
                                     card.centerXAnchor.constraint(equalTo: box.centerXAnchor), card.topAnchor.constraint(equalTo: box.topAnchor, constant: Self.size.height - 138)])
        card.isHidden = true
        self.pip = pip; bubble = card; panel = p; stage = box
    }

    /// Yours again, and Pip goes home. What has not been opened yet stays closed.
    func letGo() { if step == .reach || step == .carry { leave() } }

    /// Back into the timer.
    func leave() {
        clock?.invalidate(); clock = nil
        if step == .wait { return gone() }
        guard let panel, step != .leave, step != .none else { return }
        step = .leave
        pip?.mood = .happy
        guard !Self.still, app.panel.isVisible else { return gone() }
        let h = app.panel.frame
        x.to = h.midX - Self.middle.x; y.to = h.midY - Self.middle.y; grow.to = 0.12; lean.to = 0
        x.pull = 15; y.pull = 15; grow.pull = 17
        bubble?.isHidden = true
        panel.ignoresMouseEvents = true
        run()
    }
    private func gone() {
        clock?.invalidate(); clock = nil; link?.invalidate(); link = nil
        panel?.orderOut(nil); panel = nil; stage = nil; bubble = nil; pip = nil; made = nil
        ready = { .never }; open = {}
        step = .none
    }

    private func take() {
        step = .carry
        since = now()
        app.sounds.play(.land)
        pip?.mood = .push // it is heavy
        pip?.hop()
        open()
        let p = hands.place
        x = Spring(origin(p).x, pull: 6.5); y = Spring(origin(p).y, pull: 6.5)
    }
    private func tell() {
        step = .tell
        since = Self.now
        lean.to = 0
        pip?.mood = .happy
        if !Self.still { pip?.rock(x.v < 0 ? -0.3 : 0.3) } // set down, and rocks to a stop
        bubble?.isHidden = false
        if !Self.still { bubble?.layer?.add(Self.pop, forKey: "pop") }
        clock = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            guard let self, step == .tell else { return }
            // Long enough to read, or until you are working again.
            let t = Self.now - since, over = panel?.frame.contains(hands.place) == true && hands.moved < t
            if t > (over ? 9 : 5) || t > 0.6 && !over && hands.pressed < 0.25 { leave() }
        }
    }
    private static var pop: CAAnimation {
        let a = CABasicAnimation(keyPath: "opacity"), b = CASpringAnimation(keyPath: "transform.translation.y"), g = CAAnimationGroup()
        a.fromValue = 0; a.toValue = 1; a.duration = 0.12
        b.fromValue = 14; b.toValue = 0; b.stiffness = 420; b.damping = 24; b.duration = b.settlingDuration
        g.animations = [a, b]; g.duration = 0.5
        return g
    }

    private func run() {
        guard link == nil else { return }
        stage?.displayIfNeeded()
        last = nil
        link = stage?.displayLink(target: self, selector: #selector(tock))
        link?.add(to: .main, forMode: .common)
    }
    @objc private func tock(_ l: CADisplayLink) {
        let dt = CGFloat(min(last.map { l.targetTimestamp - $0 } ?? l.duration, 1 / 30))
        last = l.targetTimestamp
        fly(dt)
    }
    /// One picture further.
    func fly(_ dt: CGFloat) {
        let t = now() - since, fresh = Double(dt) * 1.6
        switch step {
        case .reach:
            // On the way it can still turn out to be nothing: you ended the timer, went back by yourself or picked up a call.
            if takes || t <= 0.25, Calls.known == true || ready() == .never { return leave() }
            guard takes else { // no pointer to fetch: straight to your work
                if t > 0.25 { let o = open; open = {}; o() }
                let o = origin(goal); x.to = o.x; y.to = o.y
                if near(1) { tell() }
                break
            }
            if hands.pressed < fresh { return leave() }
            let o = origin(hands.place); x.to = o.x; y.to = o.y // after it, wherever it goes
            if near(3), hands.moved > 0.2, !hands.holding { take() } else if t > 6 { return leave() }
        case .carry:
            // One stray count is a shaky desk. Two is a hand.
            if hands.moved < fresh { touches += 1 }
            // It takes a second. When the screen was off in the middle of it, the moment is gone.
            if touches > 1 || hands.pressed < fresh || hands.holding || Calls.known == true || t > 5 { return leave() }
            if t > 0.16 {
                let o = origin(goal); x.to = o.x; y.to = o.y
                lean.to = max(-0.3, min(0.3, -x.v / 4200))
                if t > 0.5, near(1) { tell() }
            }
        default: break
        }
        x.step(dt); y.step(dt); grow.step(dt); lean.step(dt)
        if step == .carry { hands.put(NSPoint(x: x.x + Self.grip.x, y: y.x + Self.grip.y)) }
        if step == .leave, x.rests(12), y.rests(12), grow.rests(0.06) { return gone() }
        if step == .tell, near(0.25), grow.rests(0.003), lean.rests(0.002) { x.settle(); y.settle(); grow.settle(); lean.settle(); link?.invalidate(); link = nil }
        place()
    }
    private func near(_ d: CGFloat) -> Bool { abs(x.x - x.to) < d && abs(y.x - y.to) < d }
    private func place() {
        guard let panel, let layer = stage?.layer else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let c = Self.middle, k = grow.x
        layer.setAffineTransform(CGAffineTransform(translationX: c.x, y: c.y).rotated(by: lean.x).scaledBy(x: k, y: k).translatedBy(x: -c.x, y: -c.y))
        layer.opacity = Float(step == .leave ? min(1, max(0, (k - 0.12) * 4)) : min(1, k * 1.6))
        CATransaction.commit()
        panel.setFrameOrigin(NSPoint(x: x.x.rounded(), y: y.x.rounded()))
    }

    /// The window in front of an app. Its place is all that is asked, never what is in it.
    static func window(of app: NSRunningApplication) -> NSRect? {
        guard let top = NSScreen.screens.first?.frame.maxY, let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return nil }
        for w in all where w[kCGWindowOwnerPID as String] as? pid_t == app.processIdentifier && w[kCGWindowLayer as String] as? Int == 0 {
            guard let b = w[kCGWindowBounds as String] as? NSDictionary, let r = CGRect(dictionaryRepresentation: b), r.width > 200, r.height > 150 else { continue }
            return NSRect(x: r.minX, y: top - r.maxY, width: r.width, height: r.height)
        }
        return nil
    }

    private final class Card: NSView {
        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            shadow = NSShadow()
            layer?.cornerRadius = 20; layer?.cornerCurve = .continuous
            layer?.shadowOpacity = 0.24; layer?.shadowRadius = 12; layer?.shadowOffset = CGSize(width: 0, height: -4)
        }
        required init?(coder: NSCoder) { fatalError() }
        override var wantsUpdateLayer: Bool { true }
        override func updateLayer() { effectiveAppearance.performAsCurrentDrawingAppearance { layer?.backgroundColor = NSColor.textBackgroundColor.cgColor } }
    }
}

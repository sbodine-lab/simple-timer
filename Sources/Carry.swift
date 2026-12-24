import AppKit

/// Somewhere you were: an app, and the page when it was a browser. Kept in memory only, never written down.
struct Spot {
    var app: NSRunningApplication, address: String?, place: Focus.Place

    /// Brings it back to the front, on the same tab if that is still open.
    func open() {
        guard !app.isTerminated, let home = app.bundleURL else { return }
        func front() {
            let c = NSWorkspace.OpenConfiguration()
            c.activates = true
            NSWorkspace.shared.openApplication(at: home, configuration: c)
        }
        guard let address, let browser = Browser.known[app.bundleIdentifier ?? ""], let url = URL(string: address) else { return front() }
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

/// Pip jumps out of the timer, holds up what you should be doing and carries it to the middle of the screen.
final class Carrier {
    private unowned let app: AppDelegate
    private(set) var panel: NSPanel?
    private var stage: NSView?, link: CADisplayLink?, last: CFTimeInterval?
    private var x = Spring(0), y = Spring(0), grow = Spring(1)
    private var leaving = false, landed: (() -> Void)?
    private var round = 0
    private static let size = NSSize(width: 360, height: 330)

    init(app: AppDelegate) { self.app = app }
    private static var still: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion || !Stage.moves }

    struct Words { var title: String, reason: String }

    func show(_ words: Words, work: Spot?, from home: NSRect, forWork: @escaping () -> Void, halfway: @escaping () -> Void) {
        gone() // the last one may still be on its way home
        leaving = false
        let p = NSPanel(contentRect: NSRect(origin: .zero, size: Self.size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false
        p.level = .statusBar; p.hidesOnDeactivate = false; p.isReleasedWhenClosed = false; p.animationBehavior = .none
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        let root = NSView(frame: NSRect(origin: .zero, size: Self.size)), box = NSView(frame: root.bounds)
        box.wantsLayer = true
        root.addSubview(box)
        p.contentView = root

        // Pip underneath, looking up at what it is holding.
        let pip = PipView(.wow, app.game.wearing.filter { id in !(Gift.extras + Gift.all).contains { $0.id == id && $0.spot == .head } }, side: 124)
        pip.translatesAutoresizingMaskIntoConstraints = true
        pip.frame = NSRect(x: (Self.size.width - 124) / 2, y: 6, width: 124, height: 94)
        box.addSubview(pip)
        let card = Card(frame: NSRect(x: 16, y: 88, width: Self.size.width - 32, height: 226))
        box.addSubview(card)
        func text(_ s: String, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor) -> NSTextField {
            let l = NSTextField(wrappingLabelWithString: s)
            l.font = roundedFont(size, weight); l.textColor = color; l.alignment = .center; l.isSelectable = false
            l.maximumNumberOfLines = 2
            l.widthAnchor.constraint(equalToConstant: card.frame.width - 44).isActive = true
            return l
        }
        let icon = NSImageView(image: work?.app.icon ?? Icon.image("clock"))
        icon.widthAnchor.constraint(equalToConstant: 46).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 46).isActive = true
        icon.imageScaling = .scaleProportionallyUpOrDown
        let back = BubbleButton("Back to it") { [weak self] in self?.app.sounds.play(.tap); self?.leave() }
        back.keyEquivalent = ""
        let stack = NSStackView(views: [icon, text(words.title, 21, .bold, .labelColor), text(words.reason, 13, .medium, .secondaryLabelColor), back,
                                        BubbleButton("This is for work", filled: false) { [weak self] in self?.leave(); forWork() }])
        stack.orientation = .vertical
        stack.spacing = 6
        stack.setCustomSpacing(12, after: stack.views[2])
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)
        NSLayoutConstraint.activate([stack.centerXAnchor.constraint(equalTo: card.centerXAnchor), stack.centerYAnchor.constraint(equalTo: card.centerYAnchor)])

        let mouse = NSEvent.mouseLocation, area = (NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main)?.visibleFrame ?? home
        let start = NSPoint(x: home.midX - Self.size.width / 2, y: home.midY - 50)
        x = Spring(start.x, to: area.midX - Self.size.width / 2, pull: 9)
        y = Spring(start.y, to: area.midY - Self.size.height / 2, pull: 9)
        grow = Spring(0.25, to: 1, pull: 13)
        panel = p; stage = box
        landed = nil
        if Self.still { x.settle(); y.settle(); grow.settle() }
        place()
        p.orderFrontRegardless()
        app.sounds.play(.whoosh)
        if Self.still { halfway() } else { run(); let mine = round; DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { [weak self] in if self?.round == mine { halfway() } } }
        let mine = round
        DispatchQueue.main.asyncAfter(deadline: .now() + 9) { [weak self] in if self?.round == mine { self?.leave() } }
    }

    /// Back into the timer.
    func leave() {
        guard let panel, !leaving else { return }
        leaving = true
        guard !Self.still, app.panel.isVisible else { return gone() }
        let home = app.panel.frame
        x.to = home.midX - Self.size.width / 2; y.to = home.midY - 50; grow.to = 0.12
        x.pull = 15; y.pull = 15; grow.pull = 17
        panel.ignoresMouseEvents = true
        landed = { [weak self] in self?.gone() }
        run()
    }
    private func gone() { round += 1; link?.invalidate(); link = nil; panel?.orderOut(nil); panel = nil; stage = nil }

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
        x.step(dt); y.step(dt); grow.step(dt)
        // Small enough to be hidden by the timer: no need to wait for the very end.
        if x.rests(leaving ? 12 : 0.25), y.rests(leaving ? 12 : 0.25), grow.rests(leaving ? 0.06 : 0.003) {
            link?.invalidate(); link = nil
            if !leaving { x.settle(); y.settle(); grow.settle(); place() }
            landed?()
        } else { place() }
    }
    private func place() {
        guard let panel, let layer = stage?.layer else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let c = Self.size.width / 2, k = grow.x
        layer.setAffineTransform(CGAffineTransform(translationX: c, y: 50).scaledBy(x: k, y: k).translatedBy(x: -c, y: -50))
        layer.opacity = Float(leaving ? min(1, max(0, (k - 0.12) * 4)) : min(1, k * 1.6))
        CATransaction.commit()
        panel.setFrameOrigin(NSPoint(x: x.x.rounded(), y: y.x.rounded()))
    }

    private final class Card: NSView {
        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            shadow = NSShadow()
            layer?.cornerRadius = 26; layer?.cornerCurve = .continuous
            layer?.shadowOpacity = 0.28; layer?.shadowRadius = 14; layer?.shadowOffset = CGSize(width: 0, height: -5)
        }
        required init?(coder: NSCoder) { fatalError() }
        override var wantsUpdateLayer: Bool { true }
        override func updateLayer() { effectiveAppearance.performAsCurrentDrawingAppearance { layer?.backgroundColor = NSColor.textBackgroundColor.cgColor } }
    }
}

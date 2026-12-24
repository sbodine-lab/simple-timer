import AppKit

let coral = NSColor(srgbRed: 0.98, green: 0.28, blue: 0.38, alpha: 1)

/// A plain window with no title. It is a panel, like the timer itself, so it can open on top of a
/// full screen app, and it takes the keyboard only when invited or clicked.
final class QuietWindow: NSPanel {
    var invited = false
    /// Left and right arrows, for moving between themes.
    var onArrow: ((Int) -> Void)?
    override func keyDown(with event: NSEvent) {
        guard let onArrow, let step = [123: -1, 124: 1, 125: 4, 126: -4][Int(event.keyCode)] else { return super.keyDown(with: event) }
        onArrow(step)
    }
    override var canBecomeKey: Bool { invited }
    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown, !isKeyWindow { invited = true; makeKey() }
        super.sendEvent(event)
    }
    override func resignKey() { super.resignKey(); invited = false }
    override func cancelOperation(_ sender: Any?) { close() }
    /// Called after any of these windows closes, so the app can hand the keyboard back.
    static var onClose: () -> Void = {}
    override func close() { let was = isVisible; super.close(); (contentView as? Stage)?.settle(); if was { Self.onClose() } }

    convenience init() {
        self.init(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView, .nonactivatingPanel],
                  backing: .buffered, defer: false)
        title = "Simple Timer"
        titlebarAppearsTransparent = true
        titleVisibility = .hidden
        for b in [NSWindow.ButtonType.miniaturizeButton, .zoomButton] { standardWindowButton(b)?.isHidden = true }
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        animationBehavior = .none
        backgroundColor = .textBackgroundColor
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    func present(takeFocus: Bool) {
        // In the middle of the screen you are looking at, even if it was last open on another one.
        let opens = !isVisible && Feel.on
        if opens { alphaValue = 0 }
        let mouse = NSEvent.mouseLocation, here = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        if let here, !isVisible || screen != here {
            let area = here.visibleFrame
            setFrameOrigin(NSPoint(x: (area.midX - frame.width / 2).rounded(), y: (area.midY - frame.height / 2 + area.height * 0.03).rounded()))
        }
        if takeFocus { invited = true; makeKeyAndOrderFront(nil) } else { orderFrontRegardless() }
        if opens { NSAnimationContext.runAnimationGroup { $0.duration = 0.16; $0.timingFunction = .init(name: .easeOut); animator().alphaValue = 1 } }
    }
}

/// A round, friendly button. `filled` is the main one on a page.
final class BubbleButton: SoftButton {
    override var swell: CGFloat { filled ? 1.03 : 1.05 }
    private let press: () -> Void
    private let filled: Bool
    private let big: Bool

    init(_ title: String, filled: Bool = true, big: Bool = false, press: @escaping () -> Void) {
        self.press = press
        self.filled = filled
        self.big = big
        super.init(frame: .zero)
        self.title = title
        isBordered = false
        focusRingType = .none
        target = self
        action = #selector(fire)
        if filled, !big { keyEquivalent = "\r" } // Return moves on
        let width = big ? 76 : ceil(words.size().width) + (filled ? 56 : 16)
        widthAnchor.constraint(equalToConstant: width).isActive = true
        heightAnchor.constraint(equalToConstant: big ? 76 : filled ? 44 : 24).isActive = true
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func fire() { tick(); press() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    private var words: NSAttributedString {
        NSAttributedString(string: title, attributes: [
            .font: roundedFont(big ? 26 : filled ? 15 : 12, filled ? .bold : .medium),
            .foregroundColor: filled ? NSColor.white : .secondaryLabelColor])
    }
    override func draw(_ dirtyRect: NSRect) {
        if filled {
            (isHighlighted ? coral.blended(withFraction: 0.18, of: .black)! : coral).setFill()
            NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2).fill()
        }
        let w = words, s = w.size()
        w.draw(at: NSPoint(x: (bounds.width - s.width) / 2, y: (bounds.height - s.height) / 2))
    }
}

/// One choice of day: a big icon and how many sessions it asks for.
final class DayTile: SoftButton {
    private let day: DaySize, on: Bool, press: () -> Void
    init(_ day: DaySize, on: Bool, press: @escaping () -> Void) {
        self.day = day; self.on = on; self.press = press
        super.init(frame: .zero)
        title = day.title
        isBordered = false
        focusRingType = .none
        target = self
        action = #selector(fire)
        setAccessibilityLabel("\(day.title) day, \(day.rawValue) sessions")
        widthAnchor.constraint(equalToConstant: 136).isActive = true
        heightAnchor.constraint(equalToConstant: 150).isActive = true
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func fire() { tick(); press() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override var isFlipped: Bool { false }
    override func draw(_ dirtyRect: NSRect) {
        if on || isHighlighted {
            NSColor.quaternaryLabelColor.withAlphaComponent(isHighlighted ? 0.1 : 0.06).setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 22, yRadius: 22).fill()
        }
        func put(_ s: String, _ font: NSFont, _ color: NSColor, _ y: CGFloat) {
            let a = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color])
            a.draw(at: NSPoint(x: (bounds.width - a.size().width) / 2, y: y))
        }
        Icon.image(day.icon).draw(in: NSRect(x: (bounds.width - 104) / 2, y: 48, width: 98, height: 98), alpha: 1)
        put(day.title, roundedFont(16, .semibold), .labelColor, 30)
        put("\(day.rawValue) sessions", .systemFont(ofSize: 12), .secondaryLabelColor, 13)
    }
}


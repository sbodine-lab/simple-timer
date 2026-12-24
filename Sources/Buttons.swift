import AppKit

/// A button that comes up a touch under the pointer and gives when pressed. What that looks like is up to `feel`;
/// what each kind of button is made of is in Touch.swift. The things you pick from, like days and outfits, are in Tiles.swift.
class SoftButton: NSButton {
    private let press: () -> Void
    private(set) var hot = false, down = false
    private var area: NSTrackingArea?
    var swell: CGFloat { 1.05 }
    /// The corners of the ring around it when you move about with Tab.
    var corner: CGFloat { min(bounds.width, bounds.height) / 2 }

    init(_ title: String, press: @escaping () -> Void) {
        self.press = press
        super.init(frame: .zero)
        self.title = title
        wantsLayer = true
        isBordered = false
        target = self
        action = #selector(fire)
    }
    required init?(coder: NSCoder) { fatalError() }

    /// Goes down and does its thing.
    @objc func fire() { tick(); press() }
    /// By default the whole button swells and gives. Buttons with a surface of their own move that instead, so words stay sharp.
    func feel(near: Bool, down: Bool) { if Feel.on { squeeze(down ? 0.93 : near ? swell : 1) } }
    private func now(_ d: Bool) { guard d != down else { return }; down = d; feel(near: hot, down: d) }
    func size(_ width: CGFloat, _ height: CGFloat) {
        widthAnchor.constraint(equalToConstant: width).isActive = true
        heightAnchor.constraint(equalToConstant: height).isActive = true
    }

    override var isFlipped: Bool { false }
    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var focusRingMaskBounds: NSRect { bounds }
    override func drawFocusRingMask() { NSBezierPath(roundedRect: bounds, xRadius: corner, yRadius: corner).fill() }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let area { removeTrackingArea(area) }
        area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area!)
    }
    override func mouseEntered(with event: NSEvent) { hot = true; feel(near: true, down: down) }
    override func mouseExited(with event: NSEvent) { hot = false; feel(near: false, down: down) }
    override func mouseDown(with event: NSEvent) {
        now(true)
        super.mouseDown(with: event)
        now(false)
    }
    /// Return presses it too, where you can see it.
    override func performClick(_ sender: Any?) {
        now(true)
        super.performClick(sender)
        now(false)
    }
}

extension NSAttributedString {
    /// Draws one line in the middle of `b`.
    func center(in b: CGRect, up: CGFloat = 0) {
        let s = size()
        draw(at: NSPoint(x: b.midX - s.width / 2, y: b.midY - s.height / 2 + up))
    }
}

/// A round, friendly button. `filled` is the main one on a page.
final class BubbleButton: SoftButton {
    private let filled: Bool, big: Bool
    private var key: KeyCap?, face: QuietFace?

    init(_ title: String, filled: Bool = true, big: Bool = false, press: @escaping () -> Void) {
        self.filled = filled
        self.big = big
        super.init(title, press: press)
        if filled, !big { keyEquivalent = "\r" } // Return moves on
        size(big ? 76 : ceil(words.size().width) + (filled ? 56 : 16), big ? 76 : filled ? 44 : 24)
        // The main one is a key. A quiet one is only words until you come near.
        if filled { key = KeyCap(in: layer!) } else { face = QuietFace(in: layer!) }
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        key?.layout(bounds.size, words, scale: window?.backingScaleFactor ?? 2)
    }
    override func feel(near: Bool, down: Bool) {
        key?.press(down)
        if !near { key?.point(at: nil) }
        face?.feel(near: near, down: down)
    }
    override func mouseMoved(with event: NSEvent) { key?.point(at: convert(event.locationInWindow, from: nil)) }

    private var words: NSAttributedString {
        NSAttributedString(string: title, attributes: [
            .font: roundedFont(big ? 26 : filled ? 15 : 12, filled ? .bold : .medium),
            .foregroundColor: filled ? NSColor.white : .secondaryLabelColor])
    }
    override func draw(_ dirtyRect: NSRect) {
        // A key has its words on its cap.
        face?.draw(self, surface: bounds, scale: window?.backingScaleFactor ?? 2) { words.center(in: $0) }
    }
}

/// An example you can tap to fill in.
final class Pill: SoftButton {
    private var face: QuietFace!
    override func feel(near: Bool, down: Bool) { face.feel(near: near, down: down) }

    override init(_ title: String, press: @escaping () -> Void) {
        super.init(title, press: press)
        face = QuietFace(in: layer!, rests: 1)
        size(ceil(words.size().width) + 26, 30)
    }
    required init?(coder: NSCoder) { fatalError() }

    private var words: NSAttributedString {
        NSAttributedString(string: title, attributes: [.font: roundedFont(13, .medium), .foregroundColor: NSColor.labelColor])
    }
    override func draw(_ dirtyRect: NSRect) {
        face.draw(self, surface: bounds, scale: window?.backingScaleFactor ?? 2) { words.center(in: $0) }
    }
}

/// A bare picture that does something.
final class PressButton: SoftButton {
    private let round: CGFloat
    private var face: QuietFace!
    override func feel(near: Bool, down: Bool) { face.feel(near: near, down: down) }

    /// `round` is the size of the circle it lies on. `near` is the size of one that only comes up under the pointer.
    init(image: NSImage, says what: String, round: CGFloat = 0, near: CGFloat = 22, press: @escaping () -> Void) {
        self.round = round > 0 ? round : near
        super.init("", press: press)
        face = QuietFace(in: layer!, rests: round > 0 ? 1 : 0)
        self.image = image
        toolTip = what
        setAccessibilityLabel(what)
        size(max(14, round), 28)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        let surface = NSRect(x: bounds.midX - round / 2, y: bounds.midY - round / 2, width: round, height: round)
        face.draw(self, surface: surface, scale: window?.backingScaleFactor ?? 2) { b in
            guard let i = image else { return }
            i.draw(in: NSRect(x: (b.width - i.size.width) / 2, y: (b.height - i.size.height) / 2, width: i.size.width, height: i.size.height))
        }
    }
}

/// One of the words at the top of the window. The pill behind it is drawn by the stage, which slides it from tab to tab.
final class TextTab: SoftButton {
    var on = false {
        didSet {
            guard on != oldValue else { return }
            setAccessibilityValue(on ? "chosen" : "")
            needsDisplay = true
        }
    }
    override init(_ title: String, press: @escaping () -> Void) {
        super.init(title, press: press)
        setAccessibilityValue("")
    }
    required init?(coder: NSCoder) { fatalError() }

    override var fittingSize: NSSize { NSSize(width: ceil(words.size().width) + 26, height: 28) }
    /// The tab answers on the way down, not when the finger lifts, and the word itself stays still.
    override func mouseDown(with event: NSEvent) { fire() }
    override func feel(near: Bool, down: Bool) {}

    private var words: NSAttributedString {
        NSAttributedString(string: title, attributes: [.font: roundedFont(13, .semibold), .foregroundColor: on ? NSColor.labelColor : .secondaryLabelColor])
    }
    override func draw(_ dirtyRect: NSRect) { words.center(in: bounds) }
}

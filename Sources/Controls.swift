import AppKit

func roundedFont(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
    let base = NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
    guard let d = base.fontDescriptor.withDesign(.rounded) else { return base }
    return NSFont(descriptor: d, size: size) ?? base
}

func symbol(_ name: String, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor) -> NSImage? {
    NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(
        NSImage.SymbolConfiguration(pointSize: size, weight: weight).applying(.init(paletteColors: [color])))
}

/// A capsule button. Acts the moment the mouse goes down, with no animation.
final class CapsuleButton: NSButton {
    enum Look { case chip, stop(CGFloat) }

    var onPress: () -> Void = {}
    /// The lighter click of letting go.
    /// A little larger, when the timer has space for it.
    var roomy = false { didSet { if roomy != oldValue { layout(look) } } }
    private var text: String
    private var symbolName: String?
    private var look: Look = .chip
    private var pressed = false, held = false
    var ink = NSColor.white { didSet { if ink != oldValue { needsDisplay = true } } }

    init(text: String = "", symbol: String? = nil, tip: String, onPress: @escaping () -> Void) {
        self.text = text
        symbolName = symbol
        self.onPress = onPress
        super.init(frame: .zero)
        isBordered = false
        focusRingType = .none
        refusesFirstResponder = true
        toolTip = tip
        setAccessibilityLabel(text.isEmpty ? tip : text)
        target = self
        action = #selector(accessibilityFire)
        layout(.chip)
    }
    required init?(coder: NSCoder) { fatalError() }

    @objc private func accessibilityFire() { onPress() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    func set(text: String? = nil, symbol: String? = nil, tip: String? = nil) {
        if let text, text != self.text { self.text = text; layout(look) }
        if let symbol, symbol != symbolName { symbolName = symbol; needsDisplay = true }
        if let tip, tip != toolTip { toolTip = tip; setAccessibilityLabel(text ?? tip) }
    }

    /// The word on it, or the name of the picture.
    var face: String { text.isEmpty ? symbolName ?? "" : text }

    /// Sizes the button to its content.
    func layout(_ look: Look) {
        self.look = look
        if isStop, shadow == nil {
            wantsLayer = true
            let s = NSShadow()
            s.shadowColor = NSColor.black.withAlphaComponent(0.25)
            s.shadowBlurRadius = 3
            s.shadowOffset = NSSize(width: 0, height: -1)
            shadow = s
        }
        let content = contentSize, pad = padding
        let size = NSSize(width: ceil(content.width + pad.width * 2), height: ceil(content.height + pad.height * 2))
        if size != frame.size { setFrameSize(size) }
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        // The second half of a quick double click can still land here after the button is gone.
        guard !isHiddenOrHasHiddenAncestor else { return }
        pressed = true
        held = true
        tick()
        display()
        onPress()
    }
    override func mouseUp(with event: NSEvent) { held = false; pressed = false; needsDisplay = true }
    override func viewDidHide() { super.viewDidHide(); pressed = false; needsDisplay = true }

    private var isStop: Bool { if case .stop = look { true } else { false } }
    private var fontSize: CGFloat { if case .stop(let s) = look { s } else { roomy ? 13 : 11 } }
    private var gap: CGFloat { fontSize * 0.5 }
    private var wordColor: NSColor { isStop ? NSColor(cgColor: hsb(0, 0.8, 0.55))! : ink }
    private var padding: NSSize { isStop ? NSSize(width: 0.75 * fontSize, height: 0.3 * fontSize) : roomy ? NSSize(width: 12, height: 4) : NSSize(width: 7, height: 2) }
    private var label: NSAttributedString {
        NSAttributedString(string: text, attributes: [
            .font: roundedFont(fontSize, isStop ? .bold : .semibold), .foregroundColor: wordColor])
    }
    private var icon: NSImage? {
        return symbolName.flatMap { symbol($0, fontSize, isStop ? .bold : .semibold, wordColor) }
    }
    private var contentSize: NSSize {
        let line = ceil(fontSize * 1.2)
        var w: CGFloat = 0
        if !text.isEmpty { w += label.size().width }
        if let symbolName {
            // Play and pause differ in width; keep the row from shifting.
            w += symbolName.hasPrefix("p") ? 11 : icon?.size.width ?? 0
            if !text.isEmpty { w += gap }
        }
        return NSSize(width: w, height: line)
    }

    override func draw(_ dirtyRect: NSRect) {
        // The main one stands on a foot and goes down onto it. The others are thin pieces with light on their top edge.
        // Down is at once, like the click; nothing here moves by itself.
        let light = ink == .white, foot: CGFloat = isStop ? min(1.75, bounds.height * 0.09) : 0
        var r = bounds
        r.size.height -= foot
        if pressed { r.origin.y += foot }
        let shape = NSBezierPath(roundedRect: r, xRadius: r.height / 2, yRadius: r.height / 2)
        if isStop {
            NSColor(srgbRed: 0.84, green: 0.79, blue: 0.81, alpha: 1).setFill()
            NSBezierPath(roundedRect: r.offsetBy(dx: 0, dy: bounds.maxY - r.maxY), xRadius: r.height / 2, yRadius: r.height / 2).fill()
            NSColor(white: pressed ? 0.93 : 1, alpha: 1).setFill()
            shape.fill()
        } else {
            ink.withAlphaComponent((pressed ? 0.36 : 0.2) * (light ? 1 : 0.5)).setFill()
            shape.fill()
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(rect: NSRect(x: 0, y: pressed ? r.midY + r.height * 0.1 : 0, width: r.width, height: r.height * 0.4)).addClip()
            NSColor(white: 1, alpha: light ? (pressed ? 0.12 : 0.30) : 0.4).setStroke()
            NSBezierPath(roundedRect: r.insetBy(dx: 0.5, dy: 0.5), xRadius: r.height / 2 - 0.5, yRadius: r.height / 2 - 0.5).stroke()
            NSGraphicsContext.restoreGraphicsState()
        }
        if Touch.firm { ink.withAlphaComponent(0.8).setStroke(); NSBezierPath(roundedRect: r.insetBy(dx: 0.5, dy: 0.5), xRadius: r.height / 2, yRadius: r.height / 2).stroke() }
        let sink = pressed && !isStop ? 0.5 : 0
        var x = padding.width
        if let icon {
            if text.isEmpty { x = (bounds.width - icon.size.width) / 2 }
            icon.draw(in: NSRect(x: x, y: r.midY - icon.size.height / 2 + sink,
                                 width: icon.size.width, height: icon.size.height),
                      from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            x += icon.size.width + gap
        }
        if !text.isEmpty {
            let l = label
            l.draw(at: NSPoint(x: x, y: r.midY - l.size().height / 2 + sink))
        }
    }
}

/// The hover buttons, in a line.
final class ControlRow: NSView {
    let buttons: [CapsuleButton]
    var dropOrder: [CapsuleButton] = []
    init(_ buttons: [CapsuleButton]) {
        self.buttons = buttons
        super.init(frame: .zero)
        wantsLayer = true
        buttons.forEach(addSubview)
    }
    required init?(coder: NSCoder) { fatalError() }

    func tint(_ ink: NSColor) {
        buttons.forEach { $0.ink = ink }
    }

    /// Lays the buttons out in a line. When there is no room for all of them, the ones
    /// also found in the right-click menu go first.
    func arrange(within width: CGFloat, without out: CapsuleButton? = nil) {
        var shown = buttons.filter { $0 !== out }
        func total() -> CGFloat { shown.reduce(CGFloat(shown.count - 1) * 5 + 12) { $0 + $1.frame.width } }
        for b in dropOrder where total() > width { shown.removeAll { $0 === b } }
        var x: CGFloat = 6
        let h = buttons[0].frame.height
        for b in buttons {
            let show = shown.contains { $0 === b }
            if b.isHidden == show { b.isHidden = !show }
            guard show else { continue }
            b.setFrameOrigin(NSPoint(x: x, y: 3 + (h - b.frame.height) / 2))
            x += b.frame.width + 5
        }
        setFrameSize(NSSize(width: x + 1, height: h + 6))
    }
}

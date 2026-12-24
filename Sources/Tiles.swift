import AppKit

/// A picture standing on the page that you can press. It lifts when you come near.
class StandingButton: SoftButton {
    private(set) var thing: Thing!
    /// How far it lifts.
    var lift: CGFloat { 4 }
    override func feel(near: Bool, down: Bool) { thing.to(near: near, down: down, height: lift) }
    init(_ title: String, says what: String, on: Bool, press: @escaping () -> Void) {
        super.init(title, press: press)
        thing = Thing(in: layer!)
        setAccessibilityLabel(what + (on ? ", chosen" : ""))
    }
    required init?(coder: NSCoder) { fatalError() }
}

/// An icon with its name below, underlined when chosen.
final class LabelTab: SoftButton {
    static let height: CGFloat = 70
    private let line = CALayer()
    /// Where the line was, so that it can glide over from there.
    private static var was: (mid: CGPoint, wide: CGFloat)?
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard on, window != nil else { return }
        let now = (mid: CGPoint(x: frame.midX, y: frame.minY), wide: words.size().width)
        defer { Self.was = now }
        guard Feel.on, let was = Self.was, was.mid != now.mid, let layer else { return }
        let a = CASpringAnimation(keyPath: "position"), b = CASpringAnimation(keyPath: "bounds.size.width")
        a.fromValue = NSValue(point: NSPoint(x: bounds.midX + was.mid.x - now.mid.x, y: 2 + was.mid.y - now.mid.y)); a.toValue = NSValue(point: NSPoint(x: bounds.midX, y: 2))
        b.fromValue = was.wide; b.toValue = now.wide
        for s in [a, b] { s.stiffness = 420; s.damping = 32; s.mass = 1; s.duration = min(s.settlingDuration, 0.6); line.add(s, forKey: s.keyPath) }
        layer.zPosition = 1
        thing?.to(near: false, down: true); thing?.to(near: hot, down: false)
    }
    private let on: Bool, icon: String?
    override var corner: CGFloat { 12 }
    /// A label is a small thing on the page; adding one is a round button.
    private var thing: Thing?, face: QuietFace?
    override func feel(near: Bool, down: Bool) {
        thing?.to(near: near, down: down)
        thing?.body.opacity = on || near || down ? 1 : 0.6
        face?.feel(near: near, down: down)
    }

    init(_ title: String, icon: String?, on: Bool, press: @escaping () -> Void) {
        self.on = on
        self.icon = icon
        super.init(title, press: press)
        setFrameSize(NSSize(width: max(56, ceil(words.size().width) + 10), height: Self.height))
        setAccessibilityValue(on ? "chosen" : "")
        if icon == nil { setAccessibilityLabel("Add a label") }
        if icon == nil { face = QuietFace(in: layer!, rests: 1) } else { thing = Thing(in: layer!) }
        if on { layer!.addSublayer(line) }
    }
    required init?(coder: NSCoder) { fatalError() }
    private var words: NSAttributedString {
        NSAttributedString(string: title, attributes: [
            .font: NSFont.systemFont(ofSize: 11, weight: on ? .semibold : .regular), .foregroundColor: on ? NSColor.labelColor : .secondaryLabelColor])
    }
    override func draw(_ dirtyRect: NSRect) {
        let r = NSRect(x: (bounds.width - 38) / 2, y: 26, width: 38, height: 38)
        if let icon, let thing { thing.place(r, Icon.at(38, icon, small: true).cgImage(forProposedRect: nil, context: nil, hints: nil), alpha: on || hot ? 1 : 0.6) }
        else if let plus = symbol("plus", 14, .medium, .secondaryLabelColor) {
            face?.draw(self, surface: r.insetBy(dx: 4, dy: 4), scale: window?.backingScaleFactor ?? 2) { _ in
                plus.draw(in: NSRect(x: r.midX - plus.size.width / 2, y: r.midY - plus.size.height / 2, width: plus.size.width, height: plus.size.height))
            }
        }
        let w = words
        w.draw(at: NSPoint(x: (bounds.width - w.size().width) / 2, y: 8))
        if on {
            CATransaction.begin(); CATransaction.setDisableActions(true)
            let wide = w.size().width
            line.frame = CGRect(x: (bounds.width - wide) / 2, y: 1, width: wide, height: 2)
            line.cornerRadius = 1
            line.backgroundColor = NSColor.labelColor.cgColor
            CATransaction.commit()
        }
    }
}

/// One choice of day: a big icon and how many sessions it asks for.
final class DayTile: StandingButton {
    private let day: DaySize, on: Bool
    override var corner: CGFloat { 22 }
    init(_ day: DaySize, on: Bool, press: @escaping () -> Void) {
        self.day = day; self.on = on
        super.init(day.title, says: "\(day.title) day, \(day.rawValue) sessions", on: on, press: press)
        size(136, 150)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ dirtyRect: NSRect) {
        if on { Touch.well(bounds, radius: corner, dark: Touch.dark(effectiveAppearance)) }
        func put(_ s: String, _ font: NSFont, _ color: NSColor, _ y: CGFloat) {
            let a = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color])
            a.draw(at: NSPoint(x: (bounds.width - a.size().width) / 2, y: y))
        }
        thing.place(NSRect(x: (bounds.width - 98) / 2, y: 48, width: 98, height: 98), Icon.at(98, day.icon).cgImage(forProposedRect: nil, context: nil, hints: nil))
        put(day.title, roundedFont(16, .semibold), .labelColor, 30)
        put("\(day.rawValue) sessions", .systemFont(ofSize: 12), .secondaryLabelColor, 13)
    }
}

/// A kind of work and the building it puts up. Pick as many as you like.
final class WorkTile: StandingButton {
    private let icon: String, on: Bool
    override var corner: CGFloat { 18 }
    init(_ l: Label, on: Bool, press: @escaping () -> Void) {
        icon = l.icon; self.on = on
        super.init(l.name, says: l.name, on: on, press: press)
        size(86, 112)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ dirtyRect: NSRect) {
        if on { Touch.well(bounds, radius: corner, dark: Touch.dark(effectiveAppearance), fill: accent.withAlphaComponent(0.12)) }
        thing.place(NSRect(x: 5, y: 32, width: 76, height: 76), Icon.at(76, icon).cgImage(forProposedRect: nil, context: nil, hints: nil))
        let a = NSAttributedString(string: title, attributes: [.font: roundedFont(13, .semibold), .foregroundColor: on ? accent : NSColor.labelColor])
        a.draw(at: NSPoint(x: (bounds.width - a.size().width) / 2, y: 13))
    }
}

/// A color for Pip: a bead, and the one Pip has lies in its hollow.
final class ToneDot: StandingButton {
    override var lift: CGFloat { 2 }
    private let tone: Pip.Tone, on: Bool
    init(_ tone: Pip.Tone, on: Bool, press: @escaping () -> Void) {
        self.tone = tone; self.on = on
        super.init(tone.rawValue, says: tone.rawValue.capitalized, on: on, press: press)
        size(36, 36)
    }
    required init?(coder: NSCoder) { fatalError() }
    static func row(_ app: AppDelegate, _ then: @escaping () -> Void) -> NSStackView {
        let v = NSStackView(views: Pip.Tone.allCases.map { t in
            ToneDot(t, on: t == app.game.tone) { app.game.tone = t; app.dressPip(); app.sounds.play(.pip); then() }
        })
        v.spacing = 10
        return v
    }
    override func draw(_ dirtyRect: NSRect) {
        let r = bounds.insetBy(dx: on ? 7 : 6, dy: on ? 7 : 6)
        if on { Touch.well(bounds, radius: corner, dark: Touch.dark(effectiveAppearance), fill: tone.color.withAlphaComponent(0.26)) }
        thing.place(r, Touch.picture(r.size) { Touch.bead($0, tone.color); Touch.rim($0, $0.height / 2, NSColor(white: 1, alpha: 0.5), from: 1, to: 0.4) })
    }
}

/// Something for Pip to wear. Until it is earned, it is a pale shape with the number of sessions it takes.
final class GiftTile: SoftButton {
    override var swell: CGFloat { has ? 1.09 : 1 }
    private var thing: Thing?
    override func feel(near: Bool, down: Bool) { thing?.to(near: near, down: down) }
    static let side = NSSize(width: 60, height: 66)
    private let gift: Gift, has: Bool, on: Bool
    override var corner: CGFloat { 16 }
    init(_ gift: Gift, has: Bool, on: Bool, press: @escaping () -> Void) {
        self.gift = gift; self.has = has; self.on = on
        super.init(gift.title, press: press)
        setFrameSize(Self.side)
        if has { thing = Thing(in: layer!) }
        toolTip = has ? gift.title.prefix(1).uppercased() + gift.title.dropFirst() : "After \(gift.at) session\(gift.at == 1 ? "" : "s")"
        setAccessibilityLabel(has ? "\(gift.title), \(on ? "wearing" : "not wearing")" : "\(gift.title), after \(gift.at) sessions")
        size(Self.side.width, Self.side.height)
    }
    required init?(coder: NSCoder) { fatalError() }

    private static var shapes: [String: NSImage] = [:]
    /// The same drawing with all its color taken out.
    private static func shape(_ name: String) -> NSImage {
        if let s = shapes[name] { return s }
        let i = Icon.small(name), s = NSImage(size: i.size)
        s.lockFocus()
        i.draw(in: NSRect(origin: .zero, size: i.size))
        NSColor.gray.set()
        NSRect(origin: .zero, size: i.size).fill(using: .sourceAtop)
        s.unlockFocus()
        shapes[name] = s
        return s
    }
    override func draw(_ dirtyRect: NSRect) {
        // What Pip has on is out of its place.
        if on { Touch.well(bounds.insetBy(dx: 2, dy: 3), radius: corner, dark: Touch.dark(effectiveAppearance), fill: accent.withAlphaComponent(0.12)) }
        let name = gift == .gold ? "gold-happy" : "wear-" + gift.id, size: CGFloat = has ? 42 : 32
        let r = NSRect(x: (bounds.width - size) / 2, y: has ? (bounds.height - size) / 2 : 24, width: size, height: size)
        if has { thing?.place(r, Icon.at(size, name, small: true).cgImage(forProposedRect: nil, context: nil, hints: nil)); return }
        Self.shape(name).draw(in: r, alpha: 0.22)
        let a = NSAttributedString(string: "\(gift.at)", attributes: [.font: roundedFont(11, .semibold), .foregroundColor: NSColor.tertiaryLabelColor])
        a.draw(at: NSPoint(x: (bounds.width - a.size().width) / 2, y: 7))
    }
}

/// One day of the week: a letter over a dot.
final class DayDot: NSView {
    private let letter: String, mark: Game.Mark, today: Bool, press: (NSView) -> Void
    init(_ letter: String, _ mark: Game.Mark, today: Bool, press: @escaping (NSView) -> Void) {
        self.press = press
        self.letter = letter; self.mark = mark; self.today = today
        super.init(frame: .zero)
        widthAnchor.constraint(equalToConstant: 16).isActive = true
        heightAnchor.constraint(equalToConstant: 28).isActive = true
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        toolTip = "See this day"
    }
    required init?(coder: NSCoder) { fatalError() }
    override func accessibilityPerformPress() -> Bool { press(self); return true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { tick(); press(self) }
    override func draw(_ dirtyRect: NSRect) {
        let s = NSAttributedString(string: letter, attributes: [
            .font: roundedFont(10, today ? .bold : .medium), .foregroundColor: today ? NSColor.labelColor : .tertiaryLabelColor])
        s.draw(at: NSPoint(x: 8 - s.size().width / 2, y: 15))
        // A bead for a full day, a pale one for part of it, and an empty hollow.
        let spot = NSRect(x: 3.5, y: 2.5, width: 9, height: 9), dark = Touch.dark(effectiveAppearance)
        if mark == .met { Touch.bead(spot) }
        else { Touch.well(spot, radius: 4.5, dark: dark); if mark == .some { Touch.bead(spot.insetBy(dx: 2, dy: 2)) } }
    }
}

/// How close the next present is.
final class Bar: NSView {
    private let fraction: CGFloat
    init(_ fraction: CGFloat) {
        self.fraction = fraction
        super.init(frame: .zero)
        widthAnchor.constraint(equalToConstant: 220).isActive = true
        heightAnchor.constraint(equalToConstant: 8).isActive = true
    }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ dirtyRect: NSRect) {
        Touch.well(bounds, radius: 4, dark: Touch.dark(effectiveAppearance))
        if fraction > 0 { Touch.bead(NSRect(x: 0, y: 0, width: max(8, bounds.width * fraction), height: 8)) }
    }
}

/// Centred rows that wrap.
final class FlowView: NSView {
    init(_ views: [NSView], width: CGFloat, line: CGFloat, gap: CGFloat) {
        var rows: [[NSView]] = [[]], used: CGFloat = 0
        for v in views {
            if used + v.frame.width > width, !rows[rows.count - 1].isEmpty { rows.append([]); used = 0 }
            rows[rows.count - 1].append(v)
            used += v.frame.width + gap
        }
        let height = CGFloat(rows.count) * (line + gap) - gap
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: height))
        for (i, row) in rows.enumerated() {
            var x = (width - row.reduce(-gap) { $0 + $1.frame.width + gap }) / 2
            for v in row {
                v.setFrameOrigin(NSPoint(x: x.rounded(), y: height - CGFloat(i) * (line + gap) - line + (line - v.frame.height) / 2))
                addSubview(v)
                x += v.frame.width + gap
            }
        }
        widthAnchor.constraint(equalToConstant: width).isActive = true
        heightAnchor.constraint(equalToConstant: height).isActive = true
    }
    required init?(coder: NSCoder) { fatalError() }
}

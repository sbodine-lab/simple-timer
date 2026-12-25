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
        if on { Touch.well(bounds, radius: corner, dark: Touch.dark(effectiveAppearance), fill: accent.withAlphaComponent(0.12)) }
        func put(_ s: String, _ font: NSFont, _ color: NSColor, _ y: CGFloat) {
            let a = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color])
            a.draw(at: NSPoint(x: (bounds.width - a.size().width) / 2, y: y))
        }
        thing.place(NSRect(x: (bounds.width - 98) / 2, y: 48, width: 98, height: 98), Icon.at(98, day.icon).cgImage(forProposedRect: nil, context: nil, hints: nil))
        put(day.title, roundedFont(16, .semibold), on ? Look.accentWords : .labelColor, 30)
        put("\(day.rawValue) sessions", .systemFont(ofSize: 12), .secondaryLabelColor, 13)
    }
}

/// A kind of work and the building it puts up. Pick as many as you like.
final class WorkTile: StandingButton {
    enum Size { case tiny, small, big
        /// The tile, its picture, how high that stands, and the words.
        fileprivate var look: (NSSize, CGFloat, CGFloat, CGFloat, CGFloat) {
            switch self {
            case .tiny: (NSSize(width: 77, height: 69), 44, 22, 11, 6)
            case .small: (NSSize(width: 88, height: 96), 62, 28, 12, 10)
            case .big: (NSSize(width: 86, height: 112), 76, 32, 13, 13)
            }
        }
    }
    private let icon: String, on: Bool, big: Size
    override var corner: CGFloat { big == .tiny ? 14 : 18 }
    init(_ l: Label, on: Bool, size: Size = .big, press: @escaping () -> Void) {
        icon = l.icon; self.on = on; big = size
        super.init(l.name, says: l.name, on: on, press: press)
        self.size(size.look.0.width, size.look.0.height)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ dirtyRect: NSRect) {
        let (_, side, up, letters, low) = big.look
        if on { Touch.well(bounds.insetBy(dx: big == .tiny ? 2 : 0, dy: big == .tiny ? 1 : 0), radius: corner, dark: Touch.dark(effectiveAppearance), fill: accent.withAlphaComponent(0.12)) }
        thing.place(NSRect(x: (bounds.width - side) / 2, y: up, width: side, height: side), Icon.at(side, icon).cgImage(forProposedRect: nil, context: nil, hints: nil))
        let p = NSMutableParagraphStyle(), room = bounds.width - 6
        p.alignment = .center; p.lineBreakMode = .byTruncatingTail
        var a = NSAttributedString(), s = letters
        repeat { a = NSAttributedString(string: title, attributes: [.font: roundedFont(s, .semibold), .foregroundColor: on ? Look.accentWords : NSColor.labelColor, .paragraphStyle: p]); s -= 0.5 } while a.size().width > room && s >= 9.5
        a.draw(with: NSRect(x: 3, y: low, width: room, height: a.size().height), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    }
}

/// Which building a kind of work puts up: the one now. A click opens all of them.
final class BuildingPicker: SoftButton {
    private(set) var icon: String
    private let side: CGFloat
    private var face: QuietFace!, open: NSPopover?
    override var corner: CGFloat { bounds.height / 2 }
    override func feel(near: Bool, down: Bool) { face.feel(near: near, down: down) }
    init(_ icon: String, side: CGFloat = 26, picked: @escaping (String) -> Void) {
        self.icon = icon; self.side = side
        var tell: () -> Void = {}
        super.init("", press: { tell() })
        tell = { [weak self] in
            guard let self else { return }
            open = BuildingGrid.show(from: self, self.icon) { [weak self] i in self?.show(i); picked(i) }
        }
        face = QuietFace(in: layer!, rests: 1)
        setFrameSize(NSSize(width: side + 26, height: side + 8))
        size(side + 26, side + 8)
        toolTip = "Pick its building"
        say()
    }
    required init?(coder: NSCoder) { fatalError() }
    /// It goes along with the name while that is being typed.
    func show(_ i: String) { guard i != icon else { return }; icon = i; say(); needsDisplay = true }
    private func say() { setAccessibilityLabel("Building: " + Game.building(named: icon)) }
    override func draw(_ dirtyRect: NSRect) {
        let i = Icon.at(side, icon, small: true), v = symbol("chevron.down", 8, .bold, .secondaryLabelColor)
        face.draw(self, surface: bounds, scale: window?.backingScaleFactor ?? 2) { b in
            i.draw(in: NSRect(x: 7, y: (b.height - side) / 2, width: side, height: side))
            v.map { $0.draw(in: NSRect(x: b.width - 8 - $0.size.width, y: (b.height - $0.size.height) / 2, width: $0.size.width, height: $0.size.height)) }
        }
    }
}

/// Every building there is, as pictures. The name of the one you are at stands on top.
final class BuildingGrid: NSView {
    private final class Tile: StandingButton {
        let icon: String
        var on = false { didSet { if on != oldValue { needsDisplay = true } } }
        /// The arrow keys are here.
        var at = false { didSet { if at != oldValue { feel(near: at, down: false) } } }
        var near: () -> Void = {}
        override var corner: CGFloat { 14 }
        init(_ icon: String, _ name: String, on: Bool, press: @escaping () -> Void) {
            self.icon = icon; self.on = on
            super.init(name, says: name, on: on, press: press)
            setFrameSize(NSSize(width: BuildingGrid.side, height: BuildingGrid.side))
        }
        required init?(coder: NSCoder) { fatalError() }
        override var acceptsFirstResponder: Bool { false } // the keys belong to the grid
        override func mouseEntered(with event: NSEvent) { super.mouseEntered(with: event); near() }
        override func draw(_ dirtyRect: NSRect) {
            if on { Touch.well(bounds.insetBy(dx: 1, dy: 1), radius: corner, dark: Touch.dark(effectiveAppearance), fill: accent.withAlphaComponent(0.14)) }
            thing.place(bounds.insetBy(dx: 6, dy: 6), Icon.at(bounds.width - 12, icon, small: true).cgImage(forProposedRect: nil, context: nil, hints: nil))
        }
    }
    static let side: CGFloat = 58, columns = 6
    private var tiles: [Tile] = [], at = 0
    private let name = NSTextField(labelWithString: ""), picked: (String) -> Void

    init(_ icon: String, picked: @escaping (String) -> Void) {
        self.picked = picked
        let all = Game.buildings, n = Self.columns, rows = (all.count + n - 1) / n, side = Self.side, gap: CGFloat = 2, edge: CGFloat = 14, top: CGFloat = 40
        let wide = edge * 2 + CGFloat(n) * side + CGFloat(n - 1) * gap, high = top + CGFloat(rows) * (side + gap) - gap + edge
        super.init(frame: NSRect(x: 0, y: 0, width: wide, height: high))
        widthAnchor.constraint(equalToConstant: wide).isActive = true
        heightAnchor.constraint(equalToConstant: high).isActive = true
        name.font = roundedFont(14, .semibold)
        name.alignment = .center
        name.frame = NSRect(x: edge, y: high - 32, width: wide - edge * 2, height: 20)
        addSubview(name)
        for (i, b) in all.enumerated() {
            let row = i / n, inRow = min(n, all.count - row * n), start = (wide - CGFloat(inRow) * (side + gap) + gap) / 2
            let t = Tile(b.icon, b.name, on: b.icon == icon) { [weak self] in self?.pick(i) }
            t.setFrameOrigin(NSPoint(x: start + CGFloat(i % n) * (side + gap), y: high - top - CGFloat(row) * (side + gap) - side))
            t.near = { [weak self] in self?.look(i, keys: false) }
            tiles.append(t)
            addSubview(t)
        }
        look(all.firstIndex { $0.icon == icon } ?? 0, keys: false)
        setAccessibilityRole(.group)
        setAccessibilityLabel("Buildings")
    }
    required init?(coder: NSCoder) { fatalError() }

    private func look(_ i: Int, keys: Bool) {
        if tiles.indices.contains(at) { tiles[at].at = false }
        at = i
        tiles[i].at = keys
        name.stringValue = Game.buildings[i].name
    }
    private func pick(_ i: Int) {
        for (n, t) in tiles.enumerated() { t.on = n == i }
        look(i, keys: false)
        picked(tiles[i].icon)
    }
    override var acceptsFirstResponder: Bool { true }
    override func keyDown(with event: NSEvent) {
        let n = Self.columns
        switch event.keyCode {
        case 123: look(max(0, at - 1), keys: true)
        case 124: look(min(tiles.count - 1, at + 1), keys: true)
        case 125, 126: // straight up or down, also into the shorter last row
            let from = tiles[at].frame, row = at / n + (event.keyCode == 125 ? 1 : -1)
            if let i = tiles.indices.filter({ $0 / n == row }).min(by: { abs(tiles[$0].frame.midX - from.midX) < abs(tiles[$1].frame.midX - from.midX) }) { look(i, keys: true) }
        case 36, 49, 76: tiles[at].performClick(nil)
        default: super.keyDown(with: event)
        }
    }

    /// Opens next to something and closes with the choice.
    @discardableResult
    static func show(from v: NSView, _ icon: String, picked: @escaping (String) -> Void) -> NSPopover {
        let p = NSPopover(), c = NSViewController()
        let grid = BuildingGrid(icon) { [weak p] i in p?.close(); picked(i) }
        c.view = grid
        p.contentViewController = c
        p.behavior = .transient
        p.animates = false
        p.show(relativeTo: v.bounds, of: v, preferredEdge: .minY)
        DispatchQueue.main.async { grid.window?.makeFirstResponder(grid) }
        return p
    }
}

/// The name over the town. A click opens what there is to do with it.
final class SignButton: SoftButton {
    private let ink: NSColor
    override var corner: CGFloat { 11 }
    override func feel(near: Bool, down: Bool) { hint = near || down }
    private var hint = false { didSet { if hint != oldValue { needsDisplay = true } } }
    private let letters: NSFont
    init(_ name: String, ink: NSColor, width: CGFloat, press: @escaping () -> Void) {
        self.ink = ink
        var s: CGFloat = 24
        while s > 17, NSAttributedString(string: name, attributes: [.font: roundedFont(s, .bold)]).size().width > width - 30 { s -= 1 }
        letters = roundedFont(s, .bold)
        super.init(name, press: press)
        size(min(width, ceil(words.size().width) + 34), 34)
        toolTip = "Name it, save a postcard"
        setAccessibilityLabel(name + ", town menu")
    }
    required init?(coder: NSCoder) { fatalError() }
    private var words: NSAttributedString {
        let p = NSMutableParagraphStyle(); p.lineBreakMode = .byTruncatingTail
        return NSAttributedString(string: title, attributes: [.font: letters, .foregroundColor: ink, .paragraphStyle: p])
    }
    override func draw(_ dirtyRect: NSRect) {
        // On the sky there is no page to stand out from, so it lies on a thin piece of light instead.
        if hint { ((ink.usingColorSpace(.sRGB)?.redComponent ?? 0) > 0.5 ? NSColor.black.withAlphaComponent(0.16) : NSColor.white.withAlphaComponent(0.38)).setFill(); NSBezierPath(roundedRect: bounds, xRadius: 11, yRadius: 11).fill() }
        let w = words, h = w.size().height, wide = min(ceil(w.size().width), bounds.width - 28)
        w.draw(with: NSRect(x: 8, y: (bounds.height - h) / 2, width: wide, height: h), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        symbol("chevron.down", 10, .bold, ink.withAlphaComponent(hint ? 1 : 0.72)).map { $0.draw(in: NSRect(x: 8 + wide + 6, y: (bounds.height - $0.size.height) / 2 - 1, width: $0.size.width, height: $0.size.height)) }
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
    static func row(_ app: AppDelegate, gap: CGFloat = 6, _ then: @escaping () -> Void) -> NSStackView {
        let v = NSStackView(views: Pip.Tone.allCases.map { t in
            ToneDot(t, on: t == app.game.tone) { app.game.tone = t; app.dressPip(); app.sounds.play(.pip); then() }
        })
        v.spacing = gap
        return v
    }
    override func draw(_ dirtyRect: NSRect) {
        let r = bounds.insetBy(dx: on ? 7 : 6, dy: on ? 7 : 6)
        if on { Touch.well(bounds, radius: corner, dark: Touch.dark(effectiveAppearance), fill: tone.color.withAlphaComponent(0.26)) }
        thing.place(r, Touch.picture(r.size) { Touch.bead($0, tone.color); Touch.rim($0, $0.height / 2, NSColor(white: 1, alpha: 0.5), from: 1, to: 0.4) })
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
            .font: roundedFont(10, today ? .bold : .medium), .foregroundColor: today ? NSColor.labelColor : .secondaryLabelColor])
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

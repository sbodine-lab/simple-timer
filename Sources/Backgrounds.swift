import AppKit

enum Theme: String, CaseIterable {
    /// In the order you pick from: four deep ones, then four soft ones.
    case original, snow, mono, tide, horizon, clay, matcha, christmas
    /// The ones that take turns, two each week. See `Weekly`.
    case aurora, moon, citrus, melon, blossom, lavender, cobalt, cloud
    static let originals: [Theme] = [.original, .snow, .mono, .tide, .horizon, .clay, .matcha, .christmas]
    var title: String {
        switch self {
        case .original: "Classic"
        case .mono: "Ink"
        case .clay: "Clay"
        case .matcha: "Matcha"
        case .blossom: "Blossom"
        case .tide: "Tide"
        case .horizon: "Horizon"
        case .christmas: "Christmas"
        case .aurora: "Aurora"
        case .moon: "Moonlight"
        case .citrus: "Citrus"
        case .melon: "Melon"
        case .snow: "Snow"
        case .lavender: "Lavender"
        case .cobalt: "Cobalt"
        case .cloud: "Cloud"
        }
    }
    /// From what is saved. The ones there were before version 8 go to the closest one now.
    static func named(_ s: String?) -> Theme {
        let old: [String: Theme] = ["subtle": .mono, "glass": .original, "paper": .clay, "sunset": .horizon, "ocean": .tide, "starry": .horizon, "lilac": .blossom, "candy": .blossom, "vinyl": .mono, "retro": .clay]
        return s.flatMap { Theme(rawValue: $0) ?? old[$0] } ?? .original
    }
    var isLight: Bool { [.snow, .clay, .matcha, .blossom, .citrus, .melon, .lavender, .cloud].contains(self) }
    /// The color of words and buttons.
    func ink(finished: Bool) -> NSColor {
        if finished { return .white }
        return switch self {
        case .clay: Look.color(0x43261C)
        case .matcha: Look.color(0x2C3A22)
        case .blossom: Look.color(0x4A2433)
        case .citrus: Look.color(0x4A3208)
        case .snow: Look.color(0x1D1D1F)
        case .lavender: Look.color(0x33274F)
        case .cloud: Look.color(0x1E3448)
        case .melon: Look.color(0x43121C)
        default: .white
        }
    }
}

private func hex(_ v: Int) -> CGColor {
    CGColor(srgbRed: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255, alpha: 1)
}
/// Between two colors.
private func mix(_ a: Int, _ b: Int, _ t: Double) -> CGColor {
    func part(_ v: Int, _ s: Int) -> Double { Double(v >> s & 255) / 255 }
    let c = [16, 8, 0].map { part(a, $0) + (part(b, $0) - part(a, $0)) * t }
    return CGColor(srgbRed: c[0], green: c[1], blue: c[2], alpha: 1)
}

func hsb(_ h: Double, _ s: Double, _ b: Double, _ a: Double = 1) -> CGColor {
    NSColor(colorSpace: .sRGB, hue: h, saturation: s, brightness: b, alpha: a).cgColor
}
func white(_ w: Double, _ a: Double = 1) -> CGColor { CGColor(srgbRed: w, green: w, blue: w, alpha: a) }

/// A layer that never animates on its own.
final class StillLayer: CALayer {
    override func action(forKey event: String) -> CAAction? { nil }
}

final class StillGradient: CAGradientLayer {
    override func action(forKey event: String) -> CAAction? { nil }
}

/// A shape that never animates on its own.
final class StillShape: CAShapeLayer {
    override func action(forKey event: String) -> CAAction? { nil }
}

/// The colored panel behind the time. Made of plain layers, so each second only
/// changes a width and a color; nothing is redrawn.
final class BackgroundView: NSView {
    private let base = StillLayer(), dim = StillLayer(), bar = StillLayer(), pulse = StillLayer()
    /// The few themes with one thing to show: the sun and its hill, the moon, the water.
    private let sun = StillLayer(), shape = StillShape(), glow = StillGradient(), rind = StillLayer()
    // What makes it a solid thing: the time left is a block lying in a tray, and all of it is lit from above.
    private let hollow = StillGradient(), cast = StillGradient(), brink = StillLayer(), sheen = StillGradient(), glint = StillGradient(), under = StillLayer()
    private var over = false
    /// Under a finger.
    var pressed = false { didSet { under.isHidden = !pressed } }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        let root = layer!
        root.cornerCurve = .continuous
        root.masksToBounds = true
        pulse.backgroundColor = white(1)
        pulse.opacity = 0
        glow.startPoint = CGPoint(x: 0, y: 0.5); glow.endPoint = CGPoint(x: 1, y: 0.5)
        base.addSublayer(sun); base.addSublayer(shape)
        bar.addSublayer(glow); bar.addSublayer(rind)
        bar.masksToBounds = true
        cast.startPoint = CGPoint(x: 0, y: 0.5); cast.endPoint = CGPoint(x: 1, y: 0.5)
        glint.startPoint = cast.startPoint; glint.endPoint = cast.endPoint
        glint.colors = [white(1, 0), white(1), white(1, 0)]
        sheen.locations = [0, 0.45, 0.45, 1]
        under.backgroundColor = CGColor(gray: 0, alpha: 0.10); under.isHidden = true
        for l in [base, dim, hollow, cast, bar, brink, sheen, glint, under, pulse] { root.addSublayer(l) }
    }
    required init?(coder: NSCoder) { fatalError() }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    static func cornerRadius(_ height: CGFloat) -> CGFloat { min(18, 0.24 * height) }

    func update(theme: Theme, model: TimerModel, alarmHovered: Bool) {
        guard let root = layer else { return }
        let w = bounds.width, h = bounds.height
        let active = model.hasTimer && !model.finished, finished = model.finished
        over = finished
        let fraction = model.fraction, hue = finished ? 0 : 0.34 * fraction
        let fill = CGRect(x: 0, y: 0, width: w * fraction, height: h)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        root.cornerRadius = Self.cornerRadius(h)
        for l in [base, dim, pulse] { l.frame = bounds }
        dim.isHidden = true
        bar.isHidden = !active
        bar.frame = fill
        sun.isHidden = finished || theme != .horizon
        shape.isHidden = finished || ![.tide, .horizon, .moon].contains(theme)
        glow.isHidden = theme != .aurora
        rind.isHidden = theme != .melon
        root.borderWidth = 0

        switch theme {
        case .snow: flat(0xE8E9EB, on: 0xFFFFFF, end: 0xFA4761)
        case .lavender: flat(0xD0C3EC, on: 0xF8F6FD, end: 0x7D62BE)
        case .cobalt: flat(0x2F5FE3, on: 0x152457, end: 0xE0553F)
        case .cloud: flat(0xBFD8EC, on: 0xF5FAFD, end: 0x3D7CB0)
        case .mono: flat(0x4A4A4E, on: 0x161617, end: 0x4A4A4E)
        case .clay: flat(0xEFB59A, on: 0xFAF3EC, end: 0xC9543A)
        case .matcha: flat(0xBFD09E, on: 0xF6F6EC, end: 0x5D8040)
        case .blossom: flat(0xF6C3CF, on: 0xFDF5F6, end: 0xD4527A)
        case .citrus: flat(0xFFD566, on: 0xFFFAE8, end: 0xD9691A)
        case .christmas: flat(0xB5303A, on: 0x153F2E, end: 0xB5303A)
        case .aurora:
            flat(0x2C9C80, on: 0x111A3A, end: 0x7446B0)
            glow.frame = bounds
            glow.colors = [hex(0x2C9C80), hex(0x4C5DB4)]
        case .melon:
            flat(0xFB908E, on: 0xFFF6F3, end: 0xDB4A58)
            rind.frame = CGRect(x: fill.width - h * 0.06, y: 0, width: h * 0.06, height: h)
            rind.backgroundColor = hex(0x4C9A55)
        case .tide:
            // The time left is water, and it goes out.
            flat(nil, on: 0x12303F, end: 0xD9583F)
            shape.path = Self.wave(bounds.size, model.hasTimer ? 0.03 + 0.9 * fraction : 0.28)
            shape.fillColor = hex(0x1F7488)
        case .horizon:
            // A whole day in one session: the sun crosses the sky and is down when the time is up.
            let gone = model.hasTimer ? 1 - Double(fraction) : 0.2
            flat(nil, on: 0, end: 0xC9563F)
            if !finished { base.backgroundColor = gone < 0.6 ? mix(0x7C83BC, 0x8A6AA6, gone / 0.6) : mix(0x8A6AA6, 0x3A2F63, (gone - 0.6) / 0.4) }
            let wide = h * 0.4, land = h * 0.24, up = land - wide * 0.55 + h * 0.62 * sin(.pi * (0.25 + 0.75 * gone))
            sun.frame = CGRect(x: w * (0.88 - 0.72 * gone) - wide / 2, y: up - wide / 2, width: wide, height: wide)
            sun.cornerRadius = wide / 2
            sun.backgroundColor = mix(0xCFA0B0, 0xE0806E, gone)
            shape.path = CGPath(rect: CGRect(x: 0, y: 0, width: w, height: land), transform: nil)
            shape.fillColor = mix(0x54568F, 0x231C45, gone)
        case .moon:
            // Full at the start, and a little less of it with every minute.
            flat(nil, on: 0x23264F, end: 0xC2604A)
            shape.path = Self.phase(CGPoint(x: w - h * 0.33, y: h * 0.63), h * 0.23, model.hasTimer ? fraction : 0.12)
            shape.fillColor = hex(0xE3CB94)
        case .original:
            let color = finished ? hsb(0, 0.85, 0.85) : model.hasTimer ? hsb(hue, 0.78, 0.74) : white(0.18)
            base.backgroundColor = color
            dim.isHidden = !active
            dim.backgroundColor = CGColor(gray: 0, alpha: 0.38)
            bar.backgroundColor = color
            root.borderColor = white(1, 0.18)
            root.borderWidth = 1.5
        }
        if theme.isLight, !finished { root.borderWidth = 1; root.borderColor = CGColor(gray: 0, alpha: 0.07) } // or it is lost on a white page
        light(active: active, fill: fill, solid: theme == .original)
        if Touch.firm { root.borderWidth = 2; root.borderColor = theme.isLight && !finished ? CGColor(gray: 0, alpha: 0.7) : white(1, 0.8) }
        CATransaction.commit()
        setPulsing(finished && !alarmHovered)
    }

    /// Still water: a level with one low wave on it.
    private static func wave(_ s: CGSize, _ level: CGFloat) -> CGPath {
        let p = CGMutablePath(), y = s.height * level, a = s.height * 0.03
        p.move(to: .zero)
        for i in 0...48 { let t = CGFloat(i) / 48; p.addLine(to: CGPoint(x: s.width * t, y: y + a * sin(t * 2 * .pi))) }
        p.addLine(to: CGPoint(x: s.width, y: 0))
        p.closeSubpath()
        return p
    }

    /// The lit part of a moon: 1 is full, 0 is none of it.
    private static func phase(_ c: CGPoint, _ r: CGFloat, _ lit: CGFloat) -> CGPath {
        let p = CGMutablePath(), k = 2 * lit - 1
        for i in 0...40 { let a = .pi / 2 + CGFloat(i) / 40 * .pi; let q = CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a)); if i == 0 { p.move(to: q) } else { p.addLine(to: q) } }
        for i in 0...40 { let a = -.pi / 2 + CGFloat(i) / 40 * .pi; p.addLine(to: CGPoint(x: c.x + r * k * cos(a), y: c.y + r * sin(a))) }
        p.closeSubpath()
        return p
    }

    /// Two plain colors: the time left, and what it lies on. Without the first, the theme shows the time in its own way.
    private func flat(_ left: Int?, on tray: Int, end: Int) {
        base.backgroundColor = hex(over ? end : tray)
        bar.backgroundColor = left.map(hex)
        if left == nil { bar.isHidden = true }
    }

    /// Classic is a solid thing, lit from above: a block in a tray. The others are flat.
    private func light(active: Bool, fill: CGRect, solid: Bool) {
        let w = bounds.width, h = bounds.height, gone = w - fill.width
        for l in [hollow, cast, brink] { l.isHidden = !solid || !active || gone < 1 }
        sheen.isHidden = !solid; glint.isHidden = !solid
        under.frame = bounds
        guard solid else { return }
        // The tray is shaded under its top edge, and next to the block that stands in it.
        let deep = min(12, h * 0.16), wide = min(9, h * 0.12), dark: CGFloat = 0.30
        hollow.frame = CGRect(x: fill.width, y: h - deep, width: max(0, gone), height: deep)
        hollow.colors = [CGColor(gray: 0, alpha: 0), CGColor(gray: 0, alpha: dark)]
        cast.frame = CGRect(x: fill.width, y: 0, width: min(wide, max(0, gone)), height: h)
        cast.colors = [CGColor(gray: 0, alpha: dark), CGColor(gray: 0, alpha: 0)]
        brink.frame = CGRect(x: max(0, fill.width - 1), y: 0, width: 1, height: h)
        brink.backgroundColor = white(1, 0.34)
        sheen.frame = bounds
        sheen.colors = [CGColor(gray: 0, alpha: 0.12), CGColor(gray: 0, alpha: 0), white(1, 0), white(1, 0.11)]
        let inset = Self.cornerRadius(h) * 0.7
        glint.frame = CGRect(x: inset, y: h - 2, width: max(0, w - inset * 2), height: 1)
        glint.opacity = 0.42
    }

    /// The one animation left: a glow that says time is up. The system runs it, not the app.
    private func setPulsing(_ on: Bool) {
        let on = on && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        guard on != (pulse.animation(forKey: "alarm") != nil) else { return }
        guard on else { pulse.removeAllAnimations(); return }
        let a = CABasicAnimation(keyPath: "opacity")
        a.fromValue = 0
        a.toValue = 0.2
        a.duration = 1.3
        a.autoreverses = true
        a.repeatCount = .infinity
        a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        pulse.add(a, forKey: "alarm")
    }
}

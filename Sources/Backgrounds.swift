import AppKit

enum Theme: String, CaseIterable {
    /// In the order you pick from: four deep ones, then four soft ones.
    case original, snow, mono, tide, horizon, clay, matcha, christmas
    /// The ones that take turns, two each week. See `Weekly`.
    case aurora, moon, citrus, melon, blossom, lavender, cobalt, cloud
    case frost, cocoa, bubblegum, caramel, puddle, thunder, lagoon, sandbar, ember, pine, orbit, comet, apple, wheat, pumpkin, phantom, maple, plum
    static let originals: [Theme] = [.original, .snow, .mono, .tide, .horizon, .clay, .matcha, .christmas]
    var title: String {
        switch self {
        case .original: "Classic"
        case .mono: "Ink"
        case .moon: "Moonlight"
        default: rawValue.capitalized
        }
    }
    /// From what is saved. The ones there were before version 8 go to the closest one now.
    static func named(_ s: String?) -> Theme {
        let old: [String: Theme] = ["subtle": .mono, "glass": .original, "paper": .clay, "sunset": .horizon, "ocean": .tide, "starry": .horizon, "lilac": .blossom, "candy": .blossom, "vinyl": .mono, "retro": .clay]
        return s.flatMap { Theme(rawValue: $0) ?? old[$0] } ?? .original
    }

    /// The time left, what it lies on, the words, and the color when time is up. Flat, and at most one idea.
    struct Paint {
        var left: Int, tray: Int, ink = 0xFFFFFF, end: Int
        /// The words when time is up.
        var last = 0xFFFFFF
        /// The far end of the time left, where it runs from one color into another.
        var edge: Int?
        /// The one thing it shows, if it is more than its two colors. Drawn in `BackgroundView`.
        var idea: String?
    }
    var paint: Paint {
        switch self {
        // Classic mixes its own, from green to red. These are its first two.
        case .original: Paint(left: 0x2ABD2F, tray: 0x1A751D, end: 0xD92121, idea: "goes from green to red as the time runs out")
        case .snow: Paint(left: 0xE8E9EB, tray: 0xFFFFFF, ink: 0x1D1D1F, end: 0xFA4761)
        case .mono: Paint(left: 0x4A4A4E, tray: 0x161617, end: 0x4A4A4E)
        case .tide: Paint(left: 0x1F7488, tray: 0x12303F, end: 0xD9583F, idea: "the time left is water, and it goes out")
        case .horizon: Paint(left: 0x8A6AA6, tray: 0x3A2F63, end: 0xC9563F, idea: "the sun crosses the sky and is down when the time is up")
        case .clay: Paint(left: 0xEFB59A, tray: 0xFAF3EC, ink: 0x43261C, end: 0xC9543A)
        case .matcha: Paint(left: 0xBFD09E, tray: 0xF6F6EC, ink: 0x2C3A22, end: 0x5D8040)
        case .christmas: Paint(left: 0xB5303A, tray: 0x153F2E, end: 0xB5303A)
        // After dark
        case .aurora: Paint(left: 0x2C9C80, tray: 0x111A3A, end: 0x7446B0, edge: 0x4C5DB4, idea: "one color runs into another, like northern lights")
        case .moon: Paint(left: 0x898DBE, tray: 0x23264F, end: 0xC2604A, idea: "a full moon that wanes with the time")
        // Fruit stand
        case .citrus: Paint(left: 0xFFD566, tray: 0xFFFAE8, ink: 0x4A3208, end: 0xD9691A)
        case .melon: Paint(left: 0xFB908E, tray: 0xFFF6F3, ink: 0x43121C, end: 0xDB4A58, idea: "a green rind at the edge")
        // In bloom
        case .blossom: Paint(left: 0xF6C3CF, tray: 0xFDF5F6, ink: 0x4A2433, end: 0xD4527A)
        case .lavender: Paint(left: 0xD0C3EC, tray: 0xF8F6FD, ink: 0x33274F, end: 0x7D62BE)
        // Big sky
        case .cobalt: Paint(left: 0x2F5FE3, tray: 0x152457, end: 0xE0553F)
        case .cloud: Paint(left: 0xBFD8EC, tray: 0xF5FAFD, ink: 0x1E3448, end: 0x3D7CB0)
        // Snowed in
        case .frost: Paint(left: 0xB4E6EE, tray: 0xF2FBFD, ink: 0x0F3A46, end: 0x2A7F98)
        case .cocoa: Paint(left: 0x8A5A44, tray: 0x2E1D17, end: 0xB9583A)
        // Sweet shop
        case .bubblegum: Paint(left: 0xF78FC0, tray: 0xFDF0F7, ink: 0x4F1236, end: 0xD43C86)
        case .caramel: Paint(left: 0xC98B4C, tray: 0xFBF2E6, ink: 0x351E08, end: 0x9A5A1E)
        // Rainy day
        case .puddle: Paint(left: 0x93B0BD, tray: 0xEFF4F6, ink: 0x10272F, end: 0x3F6F84, idea: "one ring that has spread as far as the time that is gone")
        case .thunder: Paint(left: 0x5B6680, tray: 0x262C3B, end: 0xF2C53D, last: 0x2B2410, idea: "lightning yellow when time is up")
        // Seaside
        case .lagoon: Paint(left: 0x6FD6C6, tray: 0xEFFBF8, ink: 0x0B3F3B, end: 0x15857A)
        case .sandbar: Paint(left: 0xEBCF9C, tray: 0xCDEBE7, ink: 0x43330F, end: 0x2B8790, idea: "sand, and the tide comes in over it")
        // Campfire
        case .ember: Paint(left: 0xA3301F, tray: 0x2A1512, end: 0xD55F2B, edge: 0xD55F2B, idea: "glows brightest at its edge")
        case .pine: Paint(left: 0x2F6B52, tray: 0x14302A, end: 0xB0761A)
        // Deep space
        case .orbit: Paint(left: 0x3D3A78, tray: 0x100F24, end: 0x7A5BD6, idea: "a small planet that has gone as far round as the time")
        case .comet: Paint(left: 0x1B2C5C, tray: 0x0C1228, end: 0x3672D0, edge: 0x5A8ACB, idea: "a bright head and a long tail")
        // Orchard
        case .apple: Paint(left: 0x9CCB4B, tray: 0xF7FAEC, ink: 0x2D3A10, end: 0xC9382F, idea: "ripe and red when time is up")
        case .wheat: Paint(left: 0xDDB044, tray: 0xFCF6E4, ink: 0x47350C, end: 0xA8651A)
        // Trick or treat
        case .pumpkin: Paint(left: 0xDB6A1E, tray: 0x2B1736, end: 0x7A45B5)
        case .phantom: Paint(left: 0x6A46A2, tray: 0x17102A, end: 0xD6651C)
        // Fireside
        case .maple: Paint(left: 0xF08E55, tray: 0xFDF3EA, ink: 0x451F07, end: 0xC4481F)
        case .plum: Paint(left: 0x8A3F66, tray: 0x2A1525, end: 0xC94A72)
        }
    }
    /// Dark words on something light.
    var isLight: Bool { paint.ink != 0xFFFFFF }
    /// The color of words and buttons.
    func ink(finished: Bool) -> NSColor {
        let v = finished ? paint.last : paint.ink
        return v == 0xFFFFFF ? .white : Look.color(v)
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
    /// The few themes with one thing to show, on top of the time left: the sun and its hill, the moon, the water, a ring, the sand, a planet.
    private let scene = StillLayer(), sun = StillLayer(), shape = StillShape(), glow = StillGradient(), rind = StillLayer(), warmth = StillGradient()
    // What makes it a solid thing: the time left is a block lying in a tray, and all of it is lit from above.
    private let hollow = StillGradient(), cast = StillGradient(), brink = StillLayer(), sheen = StillGradient(), glint = StillGradient(), under = StillLayer()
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
        warmth.startPoint = glow.startPoint; warmth.endPoint = glow.endPoint
        for l in [sun, shape, warmth] { scene.addSublayer(l) }
        bar.addSublayer(glow); bar.addSublayer(rind)
        bar.masksToBounds = true
        cast.startPoint = CGPoint(x: 0, y: 0.5); cast.endPoint = CGPoint(x: 1, y: 0.5)
        glint.startPoint = cast.startPoint; glint.endPoint = cast.endPoint
        glint.colors = [white(1, 0), white(1), white(1, 0)]
        sheen.locations = [0, 0.45, 0.45, 1]
        under.backgroundColor = CGColor(gray: 0, alpha: 0.10); under.isHidden = true
        for l in [base, dim, hollow, cast, bar, scene, brink, sheen, glint, under, pulse] { root.addSublayer(l) }
    }
    required init?(coder: NSCoder) { fatalError() }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    static func cornerRadius(_ height: CGFloat) -> CGFloat { min(18, 0.24 * height) }

    func update(theme: Theme, model: TimerModel, alarmHovered: Bool) {
        guard let root = layer else { return }
        let w = bounds.width, h = bounds.height
        let finished = model.rings, active = model.hasTimer && !finished // one you stopped yourself keeps its colors
        let fraction = model.fraction, hue = finished ? 0 : model.open || model.finished ? 0.34 : 0.34 * fraction // counting up never runs out, so Classic stays green
        let fill = CGRect(x: 0, y: 0, width: w * fraction, height: h)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        root.cornerRadius = Self.cornerRadius(h)
        for l in [base, dim, scene, pulse] { l.frame = bounds }
        dim.isHidden = true
        bar.isHidden = !active
        bar.frame = fill
        bar.cornerRadius = 0
        sun.isHidden = finished || ![.horizon, .orbit].contains(theme)
        shape.isHidden = finished || ![.tide, .horizon, .moon, .puddle, .sandbar].contains(theme) && !(theme == .comet && active)
        shape.lineWidth = 0; shape.fillRule = .nonZero
        glow.isHidden = ![.aurora, .ember, .comet].contains(theme)
        rind.isHidden = theme != .melon
        warmth.isHidden = !active || theme != .ember
        root.borderWidth = 0

        let p = theme.paint
        if theme != .original { base.backgroundColor = hex(finished ? p.end : p.tray); bar.backgroundColor = hex(p.left) }
        switch theme {
        case .aurora:
            glow.frame = bounds
            glow.colors = [hex(p.left), hex(p.edge!)]
        case .melon:
            rind.frame = CGRect(x: fill.width - h * 0.06, y: 0, width: h * 0.06, height: h)
            rind.backgroundColor = hex(0x4C9A55)
        case .tide:
            // The time left is water, and it goes out.
            bar.isHidden = true
            shape.path = Self.wave(bounds.size, model.hasTimer ? 0.03 + 0.9 * fraction : 0.28)
            shape.fillColor = hex(p.left)
        case .horizon:
            // A whole day in one session: the sun crosses the sky and is down when the time is up.
            let gone = model.hasTimer ? 1 - Double(fraction) : 0.2
            bar.isHidden = true
            if !finished { base.backgroundColor = gone < 0.6 ? mix(0x7C83BC, 0x8A6AA6, gone / 0.6) : mix(0x8A6AA6, 0x3A2F63, (gone - 0.6) / 0.4) }
            let wide = h * 0.4, land = h * 0.24, up = land - wide * 0.55 + h * 0.62 * sin(.pi * (0.25 + 0.75 * gone))
            sun.frame = CGRect(x: w * (0.88 - 0.72 * gone) - wide / 2, y: up - wide / 2, width: wide, height: wide)
            sun.cornerRadius = wide / 2
            sun.backgroundColor = mix(0xCFA0B0, 0xE0806E, gone)
            shape.path = CGPath(rect: CGRect(x: 0, y: 0, width: w, height: land), transform: nil)
            shape.fillColor = mix(0x54568F, 0x231C45, gone)
        case .moon:
            // Full at the start, and a little less of it with every minute.
            bar.isHidden = true
            shape.path = Self.phase(CGPoint(x: w - h * 0.33, y: h * 0.63), h * 0.23, model.hasTimer ? fraction : 0.12)
            shape.fillColor = hex(p.left)
        case .puddle:
            // A drop fell at the far side. Its ring has come as far as the time that is gone, and what it passed is still.
            bar.isHidden = true
            let r = w * (model.hasTimer ? 1 - fraction : 0.16)
            if !finished { base.backgroundColor = hex(p.left) }
            shape.path = CGPath(ellipseIn: CGRect(x: w - r, y: h / 2 - r, width: r * 2, height: r * 2), transform: nil)
            shape.fillColor = hex(p.tray)
            shape.strokeColor = hex(0xC6D8DF); shape.lineWidth = max(2, h * 0.05)
        case .sandbar:
            // The time left is sand. The water has come in over the rest, with a line of foam at its edge.
            bar.isHidden = true
            shape.path = Self.shore(bounds.size, model.hasTimer ? fraction : 0.4)
            shape.fillColor = hex(p.left)
            shape.strokeColor = hex(0xF7FCFA); shape.lineWidth = max(2, h * 0.05)
        case .ember:
            // Hottest where it burns, with a little of its light on the dark next to it.
            glow.frame = bar.bounds
            glow.colors = [hex(p.left), hex(p.edge!)]
            warmth.frame = CGRect(x: fill.width, y: 0, width: h * 0.42, height: h)
            warmth.colors = [hex(p.edge!).copy(alpha: 0.38)!, hex(p.edge!).copy(alpha: 0)!]
        case .orbit:
            // Once round is the whole time.
            let gone = model.hasTimer ? 1 - fraction : 0, way = round(CGRect(x: h * 0.105, y: h * 0.105, width: w - h * 0.21, height: h * 0.79)), size = max(5, h * 0.15)
            let at = way[min(way.count - 1, Int((gone * CGFloat(way.count)).rounded()) % way.count)]
            sun.frame = CGRect(x: at.x - size / 2, y: at.y - size / 2, width: size, height: size)
            sun.cornerRadius = size / 2
            sun.backgroundColor = hex(0xDC7A42)
        case .comet:
            // The time left is its tail, and the head flies in front.
            let nose = min(h / 2, fill.width), whole = CGRect(x: -nose, y: 0, width: fill.width + nose, height: h), bright = CGMutablePath() // its round back end is out of sight
            bar.frame = whole; bar.cornerRadius = nose
            glow.frame = CGRect(x: nose, y: 0, width: fill.width, height: h)
            glow.colors = [hex(p.left), hex(p.edge!)]
            for r in [whole, whole.offsetBy(dx: -max(1.5, h * 0.05), dy: 0)] { bright.addRoundedRect(in: r, cornerWidth: nose, cornerHeight: nose) }
            shape.path = bright; shape.fillRule = .evenOdd
            shape.fillColor = hex(0x6CABF2)
        case .original:
            let color = finished ? hsb(0, 0.85, 0.85) : model.hasTimer ? hsb(hue, 0.78, 0.74) : white(0.18)
            base.backgroundColor = color
            dim.isHidden = !active
            dim.backgroundColor = CGColor(gray: 0, alpha: 0.38)
            bar.backgroundColor = color
            root.borderColor = white(1, 0.18)
            root.borderWidth = 1.5
        default: break // two plain colors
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

    /// Sand up to `x`, with one low wave along the water. It reaches past the other three sides, so only this edge has a line.
    private static func shore(_ s: CGSize, _ x: CGFloat) -> CGPath {
        let p = CGMutablePath(), out = s.height, a = s.height * 0.05
        p.move(to: CGPoint(x: -out, y: -out))
        for i in 0...32 { let t = CGFloat(i) / 32; p.addLine(to: CGPoint(x: s.width * x + a * sin(t * 2 * .pi), y: s.height * t)) }
        p.addLine(to: CGPoint(x: -out, y: s.height + out))
        p.closeSubpath()
        return p
    }

    /// Points at even steps once round, clockwise from the top: rounder than the timer, and still clear of the words.
    private var rounded: (CGRect, [CGPoint])?
    private func round(_ r: CGRect) -> [CGPoint] {
        if let rounded, rounded.0 == r { return rounded.1 }
        func at(_ t: CGFloat) -> CGPoint {
            let c = sin(t * 2 * .pi), s = cos(t * 2 * .pi), k: CGFloat = 0.62
            return CGPoint(x: r.midX + r.width / 2 * pow(abs(c), k) * (c < 0 ? -1 : 1), y: r.midY + r.height / 2 * pow(abs(s), k) * (s < 0 ? -1 : 1))
        }
        let fine = (0...720).map { at(CGFloat($0) / 720) }
        var far: [CGFloat] = [0]
        for i in 1..<fine.count { far.append(far[i - 1] + hypot(fine[i].x - fine[i - 1].x, fine[i].y - fine[i - 1].y)) }
        var i = 0
        let even = (0..<360).map { n -> CGPoint in
            let want = far.last! * CGFloat(n) / 360
            while far[i + 1] < want { i += 1 }
            let t = (want - far[i]) / max(0.0001, far[i + 1] - far[i])
            return CGPoint(x: fine[i].x + (fine[i + 1].x - fine[i].x) * t, y: fine[i].y + (fine[i + 1].y - fine[i].y) * t)
        }
        rounded = (r, even)
        return even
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

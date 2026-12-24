import AppKit

enum Theme: String, CaseIterable {
    /// In the order you pick from: four deep ones, then four soft ones.
    case original, mono, tide, horizon, clay, matcha, blossom, christmas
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
        }
    }
    /// From what is saved. The ones there were before version 8 go to the closest one now.
    static func named(_ s: String?) -> Theme {
        let old: [String: Theme] = ["subtle": .mono, "glass": .original, "paper": .clay, "sunset": .horizon, "ocean": .tide, "starry": .horizon, "lilac": .blossom, "candy": .blossom]
        return s.flatMap { Theme(rawValue: $0) ?? old[$0] } ?? .original
    }
    func neighbour(_ step: Int) -> Theme? {
        let all = Theme.allCases, i = all.firstIndex(of: self)! + step
        return all.indices.contains(i) ? all[i] : nil
    }
    var isLight: Bool { [.clay, .matcha, .blossom].contains(self) }
    /// The color of words and buttons.
    func ink(finished: Bool) -> NSColor {
        if finished { return .white }
        return switch self {
        case .clay: Look.color(0x43261C)
        case .matcha: Look.color(0x2C3A22)
        case .blossom: Look.color(0x4A2433)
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
private let gold = NSColor(srgbRed: 0.96, green: 0.8, blue: 0.4, alpha: 1)
private let berry = CGColor(srgbRed: 0.74, green: 0.1, blue: 0.14, alpha: 1)
private let pine = CGColor(srgbRed: 0.05, green: 0.24, blue: 0.14, alpha: 1)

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
    private let base = StillLayer(), dim = StillLayer(), bar = StillLayer()
    private let snow = StillLayer(), strip = StillLayer(), stripArt = StillLayer(), pulse = StillLayer()
    private let baseColors = StillGradient(), barColors = StillGradient(), sun = StillLayer(), water = StillGradient(), wave = StillShape()
    /// The swell behind the water, or the hills under the sun.
    private let far = StillShape(), near = StillShape()
    // What makes it a solid thing: the time left is a block lying in a tray, and all of it is lit from above.
    private let hollow = StillGradient(), cast = StillGradient(), brink = StillLayer(), sheen = StillGradient(), glint = StillGradient(), under = StillLayer()
    /// Under a finger.
    var pressed = false { didSet { under.isHidden = !pressed } }
    private var artSize = CGSize.zero, artTheme: Theme?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        let root = layer!
        root.cornerCurve = .continuous
        root.masksToBounds = true
        strip.masksToBounds = true
        strip.addSublayer(stripArt)
        pulse.backgroundColor = white(1)
        pulse.opacity = 0
        for g in [baseColors, barColors] { g.startPoint = CGPoint(x: 0, y: 0.5); g.endPoint = CGPoint(x: 1, y: 0.5) }
        baseColors.startPoint = CGPoint(x: 0.5, y: 0); baseColors.endPoint = CGPoint(x: 0.5, y: 1)
        water.startPoint = baseColors.startPoint; water.endPoint = baseColors.endPoint
        water.mask = wave
        base.addSublayer(baseColors); base.addSublayer(sun); base.addSublayer(far); base.addSublayer(near); base.addSublayer(water)
        bar.addSublayer(barColors)
        bar.masksToBounds = true
        cast.startPoint = CGPoint(x: 0, y: 0.5); cast.endPoint = CGPoint(x: 1, y: 0.5)
        glint.startPoint = cast.startPoint; glint.endPoint = cast.endPoint
        glint.colors = [white(1, 0), white(1), white(1, 0)]
        sheen.locations = [0, 0.45, 0.45, 1]
        under.backgroundColor = CGColor(gray: 0, alpha: 0.10); under.isHidden = true
        for l in [base, dim, hollow, cast, bar, brink, snow, strip, sheen, glint, under, pulse] { root.addSublayer(l) }
    }
    required init?(coder: NSCoder) { fatalError() }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    static func cornerRadius(_ height: CGFloat) -> CGFloat { min(18, 0.24 * height) }

    func update(theme: Theme, model: TimerModel, alarmHovered: Bool) {
        guard let root = layer else { return }
        let w = bounds.width, h = bounds.height
        let active = model.hasTimer && !model.finished, finished = model.finished
        let fraction = model.fraction, hue = finished ? 0 : 0.34 * fraction
        let fill = CGRect(x: 0, y: 0, width: w * fraction, height: h)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        root.cornerRadius = Self.cornerRadius(h)
        for l in [base, dim, snow, pulse] { l.frame = bounds }
        dim.isHidden = true
        bar.isHidden = !active
        bar.frame = fill
        snow.isHidden = finished && theme != .christmas
        far.isHidden = theme != .tide && theme != .horizon || finished
        near.isHidden = theme != .horizon || finished
        baseColors.isHidden = theme != .horizon && theme != .tide || finished
        sun.isHidden = theme != .horizon || finished
        water.isHidden = theme != .tide || finished
        barColors.isHidden = ![.clay, .matcha, .blossom].contains(theme)
        strip.isHidden = true

        switch theme {
        case .clay, .matcha, .blossom:
            let c = theme == .clay ? (0xF4C3AA, 0xEBA486, 0xF9F0E7, 0xC9543A) : theme == .matcha ? (0xCBD9AC, 0xB0C68C, 0xF6F4E6, 0x5D8040) : (0xFAD0D8, 0xF3B2C1, 0xFEF4F5, 0xD4527A)
            barColors.frame = bounds
            if artTheme != theme { barColors.colors = [hex(c.0), hex(c.1)] }
            base.backgroundColor = finished ? hex(c.3) : hex(c.2)
            bar.backgroundColor = nil
            root.borderColor = CGColor(srgbRed: 0.3, green: 0.18, blue: 0.1, alpha: 0.12)
            root.borderWidth = 1
        case .tide:
            // The time left is water, and it goes out.
            bar.isHidden = true
            baseColors.frame = bounds; water.frame = bounds
            if artTheme != theme { baseColors.colors = [hex(0x17384F), hex(0x0D2234)]; water.colors = [hex(0x11566F), hex(0x1C8799)] }
            wave.frame = bounds
            let level = model.hasTimer ? 0.04 + 0.84 * fraction : 0.3
            wave.path = Self.wave(bounds.size, level)
            far.frame = bounds; far.path = Self.wave(bounds.size, level + 0.055, from: 2.2)
            far.fillColor = hex(0x2F9FAC).copy(alpha: 0.5)
            base.backgroundColor = hex(0xD9583F)
            root.borderColor = white(1, 0.16)
            root.borderWidth = 1
        case .horizon:
            // A whole day in one session: the sun crosses the hills and is behind them when the time is up.
            bar.isHidden = true
            baseColors.frame = bounds
            let gone = model.hasTimer ? 1 - Double(fraction) : 0.2
            func through(_ day: Int, _ dusk: Int, _ night: Int) -> CGColor { gone < 0.6 ? mix(day, dusk, gone / 0.6) : mix(dusk, night, (gone - 0.6) / 0.4) }
            baseColors.colors = [through(0xE39A7C, 0xE27C62, 0x5C3B78), through(0x5B86B8, 0x6A5AA8, 0x1C1C48)]
            let wide = h * 0.42, up = 0.12 + 0.62 * sin(.pi * (0.3 + 0.75 * gone))
            sun.frame = CGRect(x: w * (0.86 - 0.7 * gone) - wide / 2, y: h * up - wide / 2, width: wide, height: wide)
            sun.cornerRadius = wide / 2
            sun.backgroundColor = through(0xFFD9A0, 0xFFC08A, 0xF08A6A).copy(alpha: 0.62)
            far.frame = bounds; near.frame = bounds
            if artSize != bounds.size || artTheme != theme { far.path = Self.hills(bounds.size, 0.34, 0.12, 1.3, 0.4); near.path = Self.hills(bounds.size, 0.17, 0.10, 1.9, 2.6) }
            far.fillColor = through(0x7E6FA6, 0x74518F, 0x33265C); near.fillColor = through(0x4C4C85, 0x4A3872, 0x1B1840)
            base.backgroundColor = hex(0xC9563F)
            root.borderColor = white(1, 0.16)
            root.borderWidth = 1
        case .original:
            let color = finished ? hsb(0, 0.85, 0.85) : model.hasTimer ? hsb(hue, 0.78, 0.74) : white(0.18)
            base.backgroundColor = color
            dim.isHidden = !active
            dim.backgroundColor = CGColor(gray: 0, alpha: 0.38)
            bar.backgroundColor = color
            root.borderColor = white(1, 0.18)
            root.borderWidth = 1.5
        case .mono:
            base.backgroundColor = white(finished ? 0.25 : 0.04)
            bar.backgroundColor = white(0.27)
            root.borderColor = white(1, finished ? 0.9 : 0.14)
            root.borderWidth = finished ? 2 : 1
        case .christmas:
            base.backgroundColor = finished ? berry : pine
            bar.backgroundColor = hsb(hue, 0.72, 0.52, 0.75)
            if artSize != bounds.size || artTheme != theme { drawStrip() }
            strip.isHidden = !active
            strip.frame = CGRect(x: 0, y: 0, width: fill.width, height: stripHeight)
            strip.backgroundColor = nil
            strip.opacity = model.running ? 1 : 0.6
            stripArt.isHidden = false
            root.borderColor = gold.withAlphaComponent(0.75).cgColor
            root.borderWidth = 1.5
        }
        if theme != .christmas { strip.opacity = 1 }
        if artSize != bounds.size || artTheme != theme { drawArt(theme) }
        artTheme = theme; artSize = bounds.size
        light(theme, active: active && theme != .tide && theme != .horizon, light: theme.isLight && !finished, fill: fill)
        if Touch.firm { root.borderWidth = 2; root.borderColor = theme.isLight && !finished ? CGColor(gray: 0, alpha: 0.7) : white(1, 0.8) }
        CATransaction.commit()
        setPulsing(finished && !alarmHovered)
    }

    /// Still water: a level with two low waves on it.
    private static func wave(_ s: CGSize, _ level: CGFloat, from: CGFloat = 0) -> CGPath {
        let p = CGMutablePath(), y = s.height * level, a = s.height * 0.035
        p.move(to: .zero)
        for i in 0...48 { let t = CGFloat(i) / 48; p.addLine(to: CGPoint(x: s.width * t, y: y + a * sin(t * 4 * .pi + from))) }
        p.addLine(to: CGPoint(x: s.width, y: 0))
        p.closeSubpath()
        return p
    }

    private static func hills(_ s: CGSize, _ level: CGFloat, _ high: CGFloat, _ many: CGFloat, _ from: CGFloat) -> CGPath {
        let p = CGMutablePath()
        p.move(to: .zero)
        for i in 0...60 {
            let t = CGFloat(i) / 60, a = t * many * 2 * .pi + from
            p.addLine(to: CGPoint(x: s.width * t, y: s.height * (level + high * (0.7 * sin(a) + 0.3 * sin(a * 2.3 + 1)))))
        }
        p.addLine(to: CGPoint(x: s.width, y: 0))
        p.closeSubpath()
        return p
    }

    /// Only places and shades of plain layers, like everything else here.
    private func light(_ theme: Theme, active: Bool, light: Bool, fill: CGRect) {
        let w = bounds.width, h = bounds.height, gone = w - fill.width
        for l in [hollow, cast, brink] { l.isHidden = !active || gone < 1 }
        // The tray is shaded under its top edge, and next to the block that stands in it.
        let deep = min(12, h * 0.16), wide = min(9, h * 0.12), dark: CGFloat = light ? 0.09 : 0.30
        hollow.frame = CGRect(x: fill.width, y: h - deep, width: max(0, gone), height: deep)
        hollow.colors = [CGColor(gray: 0, alpha: 0), CGColor(gray: 0, alpha: dark)]
        cast.frame = CGRect(x: fill.width, y: 0, width: min(wide, max(0, gone)), height: h)
        cast.colors = [CGColor(gray: 0, alpha: dark), CGColor(gray: 0, alpha: 0)]
        brink.frame = CGRect(x: max(0, fill.width - 1), y: 0, width: 1, height: h)
        brink.backgroundColor = white(1, light ? 0.7 : 0.34)
        sheen.frame = bounds; under.frame = bounds
        sheen.colors = [CGColor(gray: 0, alpha: light ? 0.045 : 0.12), CGColor(gray: 0, alpha: 0), white(1, 0), white(1, light ? 0.35 : 0.11)]
        let inset = Self.cornerRadius(h) * 0.7
        glint.frame = CGRect(x: inset, y: h - 2, width: max(0, w - inset * 2), height: 1)
        glint.opacity = light ? 0.9 : 0.42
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

    // MARK: Art

    /// What is printed on it, drawn once for each size. Quiet, and mostly clear of the time in the middle.
    private func drawArt(_ theme: Theme) {
        let scale = window?.backingScaleFactor ?? 2, w = bounds.width, h = bounds.height
        snow.contentsScale = scale
        guard [.clay, .matcha, .blossom, .christmas].contains(theme) else { snow.contents = nil; return }
        snow.contents = image(bounds.size, scale) { c in
            switch theme {
            case .clay: // two sets of arches
                c.setStrokeColor(CGColor(srgbRed: 0.72, green: 0.34, blue: 0.20, alpha: 0.13))
                c.setLineWidth(h * 0.075)
                for (x, all) in [(w - h * 0.30, [0.20, 0.36, 0.52, 0.68]), (h * 0.12, [0.16, 0.32])] as [(CGFloat, [CGFloat])] {
                    for r in all { c.addArc(center: CGPoint(x: x, y: 0), radius: h * r, startAngle: 0, endAngle: .pi, clockwise: false); c.strokePath() }
                }
            case .matcha: // a sprig in each corner
                for (x, y, turn, size) in [(w - h * 0.06, -h * 0.02, 0.62, 0.62), (h * 0.04, h * 1.02, 3.75, 0.46)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
                    c.saveGState()
                    c.translateBy(x: x, y: y); c.rotate(by: turn)
                    let long = h * size
                    c.setStrokeColor(CGColor(srgbRed: 0.33, green: 0.47, blue: 0.22, alpha: 0.38)); c.setLineWidth(max(0.7, h * 0.012))
                    c.move(to: .zero); c.addLine(to: CGPoint(x: 0, y: long)); c.strokePath()
                    c.setFillColor(CGColor(srgbRed: 0.40, green: 0.55, blue: 0.27, alpha: 0.42))
                    for i in 0..<7 {
                        c.saveGState()
                        c.translateBy(x: 0, y: i == 6 ? long : long * (0.28 + 0.24 * CGFloat(i / 2))); c.rotate(by: i == 6 ? 0 : i % 2 == 0 ? 0.95 : -0.95)
                        let l = long * 0.36, b = l * 0.24
                        c.move(to: .zero); c.addQuadCurve(to: CGPoint(x: 0, y: l), control: CGPoint(x: b * 1.6, y: l * 0.5)); c.addQuadCurve(to: .zero, control: CGPoint(x: -b * 1.6, y: l * 0.5)); c.fillPath()
                        c.restoreGState()
                    }
                    c.restoreGState()
                }
            case .blossom:
                func petal(_ l: CGFloat) {
                    c.move(to: .zero)
                    c.addCurve(to: CGPoint(x: 0, y: l * 0.88), control1: CGPoint(x: l * 0.62, y: l * 0.35), control2: CGPoint(x: l * 0.42, y: l * 1.1))
                    c.addCurve(to: .zero, control1: CGPoint(x: -l * 0.42, y: l * 1.1), control2: CGPoint(x: -l * 0.62, y: l * 0.35)); c.fillPath()
                }
                for (x, y, size, turn) in [(w - h * 0.14, h * 0.86, 0.25, 0.2), (w - h * 0.42, h * 0.99, 0.15, 0.7), (h * 0.12, h * 0.10, 0.22, 0.5), (w - h * 0.06, h * 0.52, 0.10, 0)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
                    c.saveGState(); c.translateBy(x: x, y: y); c.rotate(by: turn)
                    c.setFillColor(CGColor(srgbRed: 0.90, green: 0.42, blue: 0.55, alpha: 0.40))
                    for _ in 0..<5 { petal(h * size); c.rotate(by: 2 * .pi / 5) }
                    c.setFillColor(CGColor(srgbRed: 1, green: 0.88, blue: 0.62, alpha: 0.95)); let d = h * size * 0.17
                    c.fillEllipse(in: CGRect(x: -d, y: -d, width: d * 2, height: d * 2))
                    c.restoreGState()
                }
                c.setFillColor(CGColor(srgbRed: 0.90, green: 0.42, blue: 0.55, alpha: 0.32)) // two on their way down
                for (x, y, turn) in [(w - h * 0.62, h * 0.70, 2.0), (h * 0.40, h * 0.30, 0.9)] as [(CGFloat, CGFloat, CGFloat)] { c.saveGState(); c.translateBy(x: x, y: y); c.rotate(by: turn); petal(h * 0.10); c.restoreGState() }
            default: self.drawFlakes()
            }
        }
    }

    private func drawFlakes() {
        let w = bounds.width, h = bounds.height
        // x, y (from the top), size, all relative to the window
        for (x, y, size) in [(0.06, 0.22, 0.17), (0.94, 0.24, 0.14), (0.15, 0.72, 0.11), (0.86, 0.7, 0.12), (0.3, 0.12, 0.08), (0.72, 0.12, 0.09)] {
            let config = NSImage.SymbolConfiguration(pointSize: max(5, size * h), weight: .regular).applying(.init(paletteColors: [NSColor.white.withAlphaComponent(0.22)]))
            guard let flake = NSImage(systemSymbolName: "snowflake", accessibilityDescription: nil)?.withSymbolConfiguration(config) else { continue }
            flake.draw(at: NSPoint(x: x * w - flake.size.width / 2, y: (1 - y) * h - flake.size.height / 2), from: .zero, operation: .sourceOver, fraction: 1)
        }
    }

    private var stripHeight: CGFloat { min(max(0.09 * bounds.height, 4), 9) }
    /// The candy cane along the bottom at Christmas.
    private func drawStrip() {
        let scale = window?.backingScaleFactor ?? 2
        let w = bounds.width
        let sh = stripHeight, stripe = max(4, 0.9 * sh)
        stripArt.frame = CGRect(x: 0, y: 0, width: w, height: sh)
        stripArt.contentsScale = scale
        stripArt.contents = image(CGSize(width: w, height: sh), scale) { ctx in
            ctx.setFillColor(white(1))
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: sh))
            ctx.setFillColor(berry)
            var x = -sh
            while x < w + sh {
                ctx.addLines(between: [CGPoint(x: x, y: 0), CGPoint(x: x + stripe, y: 0),
                                       CGPoint(x: x + stripe + sh, y: sh), CGPoint(x: x + sh, y: sh)])
                ctx.fillPath()
                x += stripe * 2
            }
        }
    }

    private func image(_ size: CGSize, _ scale: CGFloat, _ draw: (CGContext) -> Void) -> CGImage? {
        guard let ctx = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale),
                                  bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.scaleBy(x: scale, y: scale)
        let old = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        draw(ctx)
        NSGraphicsContext.current = old
        return ctx.makeImage()
    }
}

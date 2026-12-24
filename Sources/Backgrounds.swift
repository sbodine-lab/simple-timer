import AppKit

enum Theme: String, CaseIterable {
    case original, paper, mono, subtle, glass, sunset, ocean, starry, matcha, lilac, candy, christmas
    var title: String {
        switch self {
        case .original: "Classic"
        case .paper: "Paper"
        case .mono: "Mono"
        case .subtle: "Subtle"
        case .glass: "Liquid Glass"
        case .sunset: "Sunset"
        case .ocean: "Ocean"
        case .starry: "Starry"
        case .matcha: "Matcha"
        case .lilac: "Lilac"
        case .candy: "Candy"
        case .christmas: "Christmas"
        }
    }
    func neighbour(_ step: Int) -> Theme? {
        let all = Theme.allCases, i = all.firstIndex(of: self)! + step
        return all.indices.contains(i) ? all[i] : nil
    }
    var isLight: Bool { self == .paper || skin?.light == true }
    /// The color of words and buttons.
    func ink(finished: Bool) -> NSColor {
        isLight && !finished ? NSColor(srgbRed: 0.17, green: 0.16, blue: 0.18, alpha: 1) : .white
    }
}

/// A theme made of two gradients.
struct Skin { var base: [CGColor]; var bar: [CGColor]; var done: CGColor; var light = false }

private func hex(_ v: Int) -> CGColor {
    CGColor(srgbRed: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255, alpha: 1)
}
private let skins: [Theme: Skin] = [
    .sunset: Skin(base: [hex(0x4A2545), hex(0x5E2B45)], bar: [hex(0x8E3B78), hex(0xE0575B), hex(0xF08A3C)], done: hex(0xE5484D)),
    .ocean: Skin(base: [hex(0x0B2F4A), hex(0x0E3B57)], bar: [hex(0x0F5E8C), hex(0x1488A6), hex(0x22A79E)], done: hex(0xE8604C)),
    .starry: Skin(base: [hex(0x0E1030), hex(0x17163D)], bar: [hex(0x2B2F7E), hex(0x5A41A8)], done: hex(0xB23A78)),
    .matcha: Skin(base: [hex(0xF7F6EA), hex(0xF1F3E0)], bar: [hex(0xB9D59A), hex(0xCFE3A9)], done: hex(0xD9536A), light: true),
    .lilac: Skin(base: [hex(0xFAF6FF), hex(0xF5EFFF)], bar: [hex(0xD3C1F7), hex(0xEBC6EE)], done: hex(0x8B5FD0), light: true),
    .candy: Skin(base: [hex(0x7A1F55), hex(0x8A2560)], bar: [hex(0xE84A8A), hex(0xF27A6B)], done: hex(0x6A4BD8)),
]
extension Theme { var skin: Skin? { skins[self] } }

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

/// The colored panel behind the time. Made of plain layers, so each second only
/// changes a width and a color; nothing is redrawn.
final class BackgroundView: NSView {
    private let base = StillLayer(), dim = StillLayer(), bar = StillLayer()
    private let snow = StillLayer(), strip = StillLayer(), stripArt = StillLayer(), pulse = StillLayer()
    private let baseColors = StillGradient(), barColors = StillGradient()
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
        base.addSublayer(baseColors)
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
        let skin = theme.skin
        snow.isHidden = theme != .christmas
        baseColors.isHidden = skin == nil || finished
        barColors.isHidden = skin == nil
        strip.isHidden = true

        switch theme {
        case .sunset, .ocean, .starry, .matcha, .lilac, .candy:
            guard let skin else { break }
            for g in [baseColors, barColors] { g.frame = bounds }
            if artTheme != theme { baseColors.colors = skin.base; barColors.colors = skin.bar }
            base.backgroundColor = skin.done
            bar.backgroundColor = nil
            root.borderColor = skin.light ? CGColor(gray: 0, alpha: 0.1) : white(1, 0.16)
            root.borderWidth = 1
        case .original:
            let color = finished ? hsb(0, 0.85, 0.85) : model.hasTimer ? hsb(hue, 0.78, 0.74) : white(0.18)
            base.backgroundColor = color
            dim.isHidden = !active
            dim.backgroundColor = CGColor(gray: 0, alpha: 0.38)
            bar.backgroundColor = color
            root.borderColor = white(1, 0.18)
            root.borderWidth = 1.5
        case .paper:
            base.backgroundColor = finished ? CGColor(srgbRed: 1, green: 0.3, blue: 0.39, alpha: 1) : white(1)
            bar.backgroundColor = CGColor(srgbRed: 1, green: 0.72, blue: 0.75, alpha: 1)
            root.borderColor = CGColor(gray: 0, alpha: 0.1)
            root.borderWidth = 1
        case .mono:
            base.backgroundColor = white(finished ? 0.25 : 0.04)
            bar.backgroundColor = white(0.27)
            root.borderColor = white(1, finished ? 0.9 : 0.14)
            root.borderWidth = finished ? 2 : 1
        case .subtle:
            base.backgroundColor = white(0.11)
            if finished {
                dim.isHidden = false
                dim.backgroundColor = hsb(0, 0.5, 0.42)
            }
            bar.backgroundColor = hsb(hue, 0.42, 0.4)
            let accent = hsb(hue, 0.62, 0.88)
            strip.isHidden = !active
            strip.frame = CGRect(x: 0, y: 0, width: fill.width, height: min(max(0.055 * h, 3), 6))
            strip.backgroundColor = accent
            stripArt.isHidden = true
            let lastMinute = model.running && model.remaining <= 60 && model.total > 60
            root.borderColor = lastMinute ? accent.copy(alpha: 0.7) : white(1, 0.1)
            root.borderWidth = lastMinute ? 2 : 1
        case .glass:
            let solid = Touch.solid // nothing shows through then
            base.backgroundColor = solid ? white(0.2) : CGColor(gray: 0, alpha: 0.32)
            if finished {
                dim.isHidden = false
                dim.backgroundColor = hsb(0, 0.85, 0.95, 0.65)
            }
            bar.backgroundColor = solid ? hsb(hue, 0.62, 0.6) : hsb(hue, 0.8, 0.9, 0.6)
            root.borderWidth = 0
        case .christmas:
            base.backgroundColor = finished ? berry : pine
            bar.backgroundColor = hsb(hue, 0.72, 0.52, 0.75)
            if artSize != bounds.size || artTheme != theme { drawChristmasArt() }
            strip.isHidden = !active
            strip.frame = CGRect(x: 0, y: 0, width: fill.width, height: stripHeight)
            strip.backgroundColor = nil
            strip.opacity = model.running ? 1 : 0.6
            stripArt.isHidden = false
            root.borderColor = gold.withAlphaComponent(0.75).cgColor
            root.borderWidth = 1.5
        }
        if theme != .christmas { strip.opacity = 1 }
        artTheme = theme
        light(theme, active: active, light: theme.isLight && !finished, fill: fill)
        if Touch.firm { root.borderWidth = 2; root.borderColor = theme.isLight && !finished ? CGColor(gray: 0, alpha: 0.7) : white(1, 0.8) }
        CATransaction.commit()
        setPulsing(finished && !alarmHovered, strong: theme != .subtle && theme != .glass)
    }

    /// Only places and shades of plain layers, like everything else here.
    private func light(_ theme: Theme, active: Bool, light: Bool, fill: CGRect) {
        let w = bounds.width, h = bounds.height, glass = theme == .glass && !Touch.solid, gone = w - fill.width
        for l in [hollow, cast, brink] { l.isHidden = !active || gone < 1 }
        // The tray is shaded under its top edge, and next to the block that stands in it.
        let deep = min(12, h * 0.16), wide = min(9, h * 0.12), dark: CGFloat = light ? 0.09 : glass ? 0.12 : 0.30
        hollow.frame = CGRect(x: fill.width, y: h - deep, width: max(0, gone), height: deep)
        hollow.colors = [CGColor(gray: 0, alpha: 0), CGColor(gray: 0, alpha: dark)]
        cast.frame = CGRect(x: fill.width, y: 0, width: min(wide, max(0, gone)), height: h)
        cast.colors = [CGColor(gray: 0, alpha: dark), CGColor(gray: 0, alpha: 0)]
        brink.frame = CGRect(x: max(0, fill.width - 1), y: 0, width: 1, height: h)
        brink.backgroundColor = white(1, light ? 0.7 : 0.34)
        // Real glass has its own light.
        sheen.isHidden = glass; glint.isHidden = glass
        sheen.frame = bounds; under.frame = bounds
        sheen.colors = [CGColor(gray: 0, alpha: light ? 0.045 : 0.12), CGColor(gray: 0, alpha: 0), white(1, 0), white(1, light ? 0.35 : 0.11)]
        let inset = Self.cornerRadius(h) * 0.7
        glint.frame = CGRect(x: inset, y: h - 2, width: max(0, w - inset * 2), height: 1)
        glint.opacity = light ? 0.9 : 0.42
    }

    /// The one animation left: a glow that says time is up. The system runs it, not the app.
    private func setPulsing(_ on: Bool, strong: Bool) {
        let on = on && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        guard on != (pulse.animation(forKey: "alarm") != nil) else { return }
        guard on else { pulse.removeAllAnimations(); return }
        let a = CABasicAnimation(keyPath: "opacity")
        a.fromValue = 0
        a.toValue = strong ? 0.32 : 0.1
        a.duration = strong ? 0.42 : 1.4
        a.autoreverses = true
        a.repeatCount = .infinity
        a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        pulse.add(a, forKey: "alarm")
    }

    // MARK: Christmas

    private var stripHeight: CGFloat { min(max(0.09 * bounds.height, 4), 9) }

    /// A few spots, clear of the time in the middle.
    private func drawScatter(_ shape: String, _ color: NSColor) {
        let scale = window?.backingScaleFactor ?? 2
        let w = bounds.width, h = bounds.height
        snow.contentsScale = scale
        snow.contents = image(bounds.size, scale) { _ in
            // x, y (from the top), size, all relative to the window
            let spots: [(Double, Double, Double)] = [
                (0.06, 0.22, 0.17), (0.94, 0.24, 0.14), (0.15, 0.72, 0.11),
                (0.86, 0.7, 0.12), (0.3, 0.12, 0.08), (0.72, 0.12, 0.09),
            ]
            for (x, y, size) in spots {
                let side = max(5, size * h)
                let config = NSImage.SymbolConfiguration(pointSize: side, weight: .regular)
                    .applying(.init(paletteColors: [color]))
                guard let flake = NSImage(systemSymbolName: shape, accessibilityDescription: nil)?
                    .withSymbolConfiguration(config) else { continue }
                flake.draw(at: NSPoint(x: x * w - flake.size.width / 2, y: (1 - y) * h - flake.size.height / 2),
                           from: .zero, operation: .sourceOver, fraction: 1)
            }
        }
    }

    private func drawChristmasArt() {
        artSize = bounds.size
        drawScatter("snowflake", NSColor.white.withAlphaComponent(0.22))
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

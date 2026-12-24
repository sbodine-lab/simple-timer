import AppKit

/// The one accent. Pip, the main buttons and whatever is chosen.
let coral = NSColor(srgbRed: 0.98, green: 0.28, blue: 0.38, alpha: 1)

/// What everything you can press is made of. The app's pictures are small clay things under one lamp, a little above
/// and to the left, and the controls belong to the same world:
///
///   well    pressed into the page: where you type, what fills up, what a chosen thing sits in
///   page    flat, for reading: words never move, scale or cast anything
///   slab    lies on the page: the chosen tab, small round buttons. Quiet buttons only become one when you come near
///   key     the one main button: thick, coral, goes down under your finger
///   thing   Pip, buildings, icons: stand on the page with a shadow, and lift towards you
///
/// Nearer means a longer, softer, paler shadow. Pressing always goes down at once and comes back on a spring (`Feel`).
/// Nothing here runs by itself: with the pointer still, there is nothing to do and nothing is drawn.
enum Touch {
    // MARK: What macOS was asked for. The tests set these.
    static var solidOverride: Bool?, firmOverride: Bool?
    /// Reduce Transparency.
    static var solid: Bool { solidOverride ?? NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency }
    /// Increase Contrast: every edge gets a line.
    static var firm: Bool { firmOverride ?? NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast }

    // MARK: The trackpad

    enum Tap {
        /// One notch of a dial: a minute scrolled, a timer meeting its place at the edge.
        case notch
        /// Something comes off the page, or will not go further.
        case lift
    }
    /// The Mac leaves these out by itself when haptics are off or no finger is on the trackpad. A press is `tick()`.
    static func feel(_ t: Tap) { NSHapticFeedbackManager.defaultPerformer.perform(t == .notch ? .alignment : .levelChange, performanceTime: .now) }

    // MARK: Drawing

    static func dark(_ a: NSAppearance) -> Bool { a.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua }

    static func picture(_ size: CGSize, scale: CGFloat = 2, _ draw: (CGRect) -> Void) -> CGImage? {
        guard size.width >= 0.5, size.height >= 0.5,
              let c = CGContext(data: nil, width: Int((size.width * scale).rounded(.up)), height: Int((size.height * scale).rounded(.up)), bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        c.scaleBy(x: scale, y: scale)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
        draw(CGRect(origin: .zero, size: size))
        NSGraphicsContext.restoreGraphicsState()
        return c.makeImage()
    }

    private static var wells: [String: NSImage] = [:]
    /// A hollow in the page: shaded under its top edge, with a thread of light along the bottom one.
    /// Draw it inside a view that is not flipped.
    static func well(_ r: NSRect, radius: CGFloat, dark: Bool, fill: NSColor? = nil) {
        let key = "\(r.size) \(radius) \(dark) \(firm) \(fill.map { "\($0)" } ?? "")"
        if let w = wells[key] { return w.draw(in: r) }
        guard let made = picture(r.size, { hollow($0, radius: radius, dark: dark, fill: fill) }) else { return }
        let w = NSImage(cgImage: made, size: r.size)
        if wells.count > 40 { wells.removeAll() }
        wells[key] = w
        w.draw(in: r)
    }
    private static func hollow(_ r: NSRect, radius: CGFloat, dark: Bool, fill: NSColor?) {
        let shape = NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius), deep = min(1, r.height / 40)
        NSGraphicsContext.saveGraphicsState()
        shape.addClip()
        (fill ?? NSColor(white: 0, alpha: dark ? 0.28 : 0.05)).setFill()
        r.fill()
        fall(into: r, radius: radius, NSColor(white: 0, alpha: dark ? 0.6 : 0.2), blur: 1.5 + 5 * deep, down: 0.5 + 1.5 * deep)
        NSGraphicsContext.restoreGraphicsState()
        rim(r, radius, NSColor(white: 1, alpha: dark ? 0.10 : 0.85), from: 0, to: 0.4)
        if firm { let l = NSBezierPath(roundedRect: r.insetBy(dx: 0.5, dy: 0.5), xRadius: radius, yRadius: radius); NSColor(white: dark ? 1 : 0, alpha: 0.55).setStroke(); l.stroke() }
    }
    /// A line of light along the edge of something, strongest at `from` and gone at `to`, both as parts of its height.
    static func rim(_ r: NSRect, _ radius: CGFloat, _ color: NSColor, from: CGFloat, to: CGFloat) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        c.saveGState()
        c.beginTransparencyLayer(auxiliaryInfo: nil)
        color.setStroke()
        NSBezierPath(roundedRect: r.insetBy(dx: 0.5, dy: 0.5), xRadius: radius - 0.5, yRadius: radius - 0.5).stroke()
        c.setBlendMode(.destinationIn)
        let fade = CGGradient(colorsSpace: nil, colors: [CGColor(gray: 0, alpha: 1), CGColor(gray: 0, alpha: 0)] as CFArray, locations: nil)!
        c.drawLinearGradient(fade, start: CGPoint(x: 0, y: r.minY + r.height * from), end: CGPoint(x: 0, y: r.minY + r.height * to), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        c.endTransparencyLayer()
        c.restoreGState()
    }

    /// The shadow of everything around a hole, inside `picture`. What casts it is drawn far away, so only the shadow is seen.
    static func fall(into r: NSRect, radius: CGFloat, _ color: NSColor, blur: CGFloat, down: CGFloat) {
        // Shadows are placed in dots, not points, whatever the scale.
        let k = NSGraphicsContext.current?.cgContext.userSpaceToDeviceSpaceTransform.a ?? 2, away = r.width + 200
        let around = NSBezierPath(rect: r.insetBy(dx: -30, dy: -30))
        around.append(NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius)); around.windingRule = .evenOdd
        around.transform(using: AffineTransform(translationByX: -away, byY: 0))
        NSGraphicsContext.current?.cgContext.setShadow(offset: CGSize(width: away * k, height: -down * k), blur: blur * k, color: color.cgColor)
        NSColor.black.setFill()
        around.fill()
    }

    /// A small round coral bead, lit from above.
    static func bead(_ r: NSRect, _ color: NSColor = coral) {
        let round = min(r.width, r.height) / 2, shape = NSBezierPath(roundedRect: r, xRadius: round, yRadius: round)
        NSGradient(starting: color.blended(withFraction: 0.16, of: .white)!, ending: color.blended(withFraction: 0.08, of: .black)!)!.draw(in: shape, angle: -90)
    }

    private static var shades: [String: CGImage] = [:]
    /// A soft round shadow, to be stretched under something.
    static let ground: CGImage = picture(CGSize(width: 64, height: 64)) { r in
        let ink = NSColor(srgbRed: 0.06, green: 0.03, blue: 0.07, alpha: 1)
        NSGradient(colors: [ink.withAlphaComponent(0.40), ink.withAlphaComponent(0.24), ink.withAlphaComponent(0.06), ink.withAlphaComponent(0)], atLocations: [0, 0.38, 0.74, 1], colorSpace: .sRGB)!
            .draw(fromCenter: NSPoint(x: 32, y: 32), radius: 0, toCenter: NSPoint(x: 32, y: 32), radius: 32, options: [])
    }!
    /// The shadow of a picture, in its own shape, with room around it: `pad` is a part of its side.
    static let pad: CGFloat = 0.15
    static func shade(of image: NSImage, side: CGFloat, key: String) -> CGImage? {
        let key = "\(key) \(Int(side))"
        if let s = shades[key] { return s }
        let whole = side * (1 + pad * 2), away: CGFloat = 4000
        let made = picture(CGSize(width: whole, height: whole)) { _ in
            let s = NSShadow()
            s.shadowColor = NSColor(srgbRed: 0.06, green: 0.05, blue: 0.10, alpha: 0.34)
            s.shadowBlurRadius = side * 0.12
            s.shadowOffset = NSSize(width: away / 2, height: 0) // the picture itself stays out of sight
            s.set()
            image.draw(in: NSRect(x: side * pad - away / 4, y: side * pad, width: side, height: side), alpha: 1)
        }
        if shades.count > 40 { shades.removeAll() }
        shades[key] = made
        return made
    }
}

/// Lies on the page. At 0 it is gone, at 1 it lies there, and towards 2 it comes up to you.
final class Slab: CALayer {
    private(set) var up: CGFloat = 0
    private var night = false, firm = false
    /// Under a finger: flat against the page and a little darker. At once, like everything pressed.
    var pressed = false {
        didSet {
            guard pressed != oldValue else { return }
            CATransaction.begin(); CATransaction.setDisableActions(true); color(); shadow(up); CATransaction.commit()
        }
    }

    override init() { super.init(); opacity = 0; borderWidth = 0.5; shadowColor = CGColor(srgbRed: 0.10, green: 0.08, blue: 0.14, alpha: 1) }
    override init(layer: Any) { super.init(layer: layer) }
    required init?(coder: NSCoder) { fatalError() }

    /// The page's colors, light or dark. Call it whenever the view draws.
    func dress(_ a: NSAppearance) {
        night = Touch.dark(a); firm = Touch.firm
        CATransaction.begin(); CATransaction.setDisableActions(true)
        color()
        borderColor = night ? CGColor(gray: 1, alpha: firm ? 0.7 : 0.13) : CGColor(gray: 0, alpha: firm ? 0.6 : 0.09)
        borderWidth = firm ? 1 : 0.5
        shadow(up)
        CATransaction.commit()
    }
    private func color() { backgroundColor = night ? CGColor(gray: pressed ? 0.20 : 0.27, alpha: 1) : CGColor(gray: pressed ? 0.94 : 1, alpha: 1) }
    func place(_ r: CGRect) {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        frame = r
        cornerRadius = min(r.width, r.height) / 2
        shadowPath = CGPath(roundedRect: CGRect(origin: .zero, size: r.size), cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
        CATransaction.commit()
    }
    private func shadow(_ h: CGFloat) {
        opacity = Float(min(1, h))
        let h = pressed ? 0.15 : h
        shadowOpacity = Float((night ? 0.5 : 0.17) * min(1, h))
        shadowRadius = 0.6 + 2 * h
        shadowOffset = CGSize(width: 0, height: -(0.4 + 1.1 * h))
    }
    func rise(to h: CGFloat, over seconds: Double = 0.16) {
        guard h != up else { return }
        up = h
        CATransaction.begin()
        if Feel.on, seconds > 0 { CATransaction.setAnimationDuration(seconds); CATransaction.setAnimationTimingFunction(.init(name: .easeOut)) } else { CATransaction.setDisableActions(true) }
        shadow(h)
        CATransaction.commit()
    }
}

/// The surface of a quiet button with its words or picture on it. `rests` is how high it lies when nobody is near.
final class QuietFace {
    let slab = Slab(), top = CALayer()
    private let rests: CGFloat
    init(in host: CALayer, rests: CGFloat = 0) {
        self.rests = rests
        host.addSublayer(slab); host.addSublayer(top)
        slab.rise(to: rests, over: 0)
    }
    /// Call it from `draw`, which macOS runs again whenever light turns to dark.
    func draw(_ v: NSView, surface: NSRect, scale: CGFloat, _ picture: (CGRect) -> Void) {
        slab.place(surface); slab.dress(v.effectiveAppearance)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        top.frame = v.bounds; top.contentsScale = scale
        top.contents = Touch.picture(v.bounds.size, scale: scale, picture)
        CATransaction.commit()
    }
    func feel(near: Bool, down: Bool) {
        slab.pressed = down
        slab.rise(to: down ? 1 : near ? rests + 1 : rests)
    }
}

/// The main button: a coral cap standing on a darker foot, with its words on top. It travels when pressed.
final class KeyCap {
    static let travel: CGFloat = 2
    private let foot = CALayer(), cap = CALayer(), shine = CAGradientLayer()
    private var size = CGSize.zero, words = "", down = false
    private static let dark = CGColor(srgbRed: 0.83, green: 0.15, blue: 0.28, alpha: 1)

    init(in host: CALayer) {
        foot.backgroundColor = Self.dark
        foot.shadowColor = CGColor(srgbRed: 0.70, green: 0.08, blue: 0.22, alpha: 1)
        for l in [foot, cap] { host.addSublayer(l) }
        cap.masksToBounds = true
        cap.contentsGravity = .resize
        shine.type = .radial
        shine.colors = [CGColor(gray: 1, alpha: 0.30), CGColor(gray: 1, alpha: 0)]
        shine.startPoint = CGPoint(x: 0.5, y: 0.5); shine.endPoint = CGPoint(x: 1, y: 1)
        shine.opacity = 0
        cap.addSublayer(shine)
    }
    func layout(_ r: CGSize, _ text: NSAttributedString, scale: CGFloat) {
        guard size != r || words != text.string || cap.contentsScale != scale else { return }
        size = r; words = text.string
        let face = CGRect(x: 0, y: Self.travel, width: r.width, height: r.height - Self.travel), round = face.height / 2
        CATransaction.begin(); CATransaction.setDisableActions(true)
        foot.frame = CGRect(x: 0, y: 0, width: r.width, height: face.height)
        foot.shadowPath = CGPath(roundedRect: foot.bounds, cornerWidth: round, cornerHeight: round, transform: nil)
        cap.bounds = CGRect(origin: .zero, size: face.size); cap.position = CGPoint(x: face.midX, y: face.midY)
        foot.cornerRadius = round; cap.cornerRadius = round
        cap.contentsScale = scale
        cap.contents = Touch.picture(face.size, scale: scale) { b in
            // With more contrast asked for, a deeper red under the white words.
            if Touch.firm { NSColor(srgbRed: 0.78, green: 0.12, blue: 0.24, alpha: 1).setFill(); b.fill() } else {
                NSGradient(colors: [NSColor(srgbRed: 1, green: 0.36, blue: 0.44, alpha: 1), coral, NSColor(srgbRed: 0.95, green: 0.24, blue: 0.35, alpha: 1)])!.draw(in: b, angle: -90)
            }
            // Light along the top edge.
            Touch.rim(b, round, NSColor(white: 1, alpha: 0.42), from: 1, to: 0.45)
            let s = text.size()
            text.draw(at: NSPoint(x: (b.width - s.width) / 2, y: (b.height - s.height) / 2 + 0.5))
        }
        let glow = face.height * 2.6
        shine.bounds = CGRect(x: 0, y: 0, width: glow, height: glow)
        press(down)
        CATransaction.commit()
    }
    /// Down at once. Up again on a spring.
    func press(_ d: Bool) {
        let was = (cap.presentation() ?? cap).position
        down = d
        CATransaction.begin(); CATransaction.setDisableActions(true)
        cap.position.y = Self.travel + (size.height - Self.travel) / 2 - (d ? Self.travel - 0.5 : 0)
        foot.shadowOpacity = d ? 0.22 : 0.30
        foot.shadowRadius = d ? 3 : 7
        foot.shadowOffset = CGSize(width: 0, height: d ? -1 : -4)
        CATransaction.commit()
        guard Feel.on else { return }
        let a = CASpringAnimation(keyPath: "position")
        a.fromValue = NSValue(point: was); a.toValue = NSValue(point: cap.position)
        a.stiffness = d ? 2600 : 620; a.damping = d ? 90 : 17; a.mass = 1
        a.duration = min(a.settlingDuration, 0.6)
        cap.add(a, forKey: "press")
    }
    /// The light follows your finger across it.
    func point(at p: CGPoint?) {
        CATransaction.begin(); CATransaction.setAnimationDuration(Feel.on ? 0.18 : 0)
        if let p { if shine.opacity == 0 { CATransaction.setDisableActions(true) }; shine.position = CGPoint(x: p.x, y: size.height * 0.8) }
        CATransaction.commit()
        CATransaction.begin(); CATransaction.setAnimationDuration(Feel.on ? 0.22 : 0)
        shine.opacity = p == nil ? 0 : 1
        CATransaction.commit()
    }
}

/// A small thing standing on the page. It lifts when you come near and is pushed down when pressed; its shadow stays where it stands.
final class Thing {
    let body = CALayer(), ground = CALayer()
    private var foot = CGPoint.zero

    init(in host: CALayer) { ground.contents = Touch.ground; ground.opacity = 0; host.addSublayer(ground); host.addSublayer(body) }
    func place(_ r: CGRect, _ image: CGImage?, alpha: CGFloat = 1) {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        body.bounds = CGRect(origin: .zero, size: r.size)
        body.anchorPoint = CGPoint(x: 0.5, y: 0); body.position = CGPoint(x: r.midX, y: r.minY)
        body.contents = image; body.opacity = Float(alpha)
        ground.frame = CGRect(x: r.midX - r.width * 0.42, y: r.minY - r.height * 0.09, width: r.width * 0.84, height: r.height * 0.26)
        CATransaction.commit()
        foot = body.position
    }
    /// `near` lifts it, `down` presses it flat.
    func to(near: Bool, down: Bool, height: CGFloat = 3) {
        let was = (body.presentation() ?? body).transform
        var t = CATransform3DIdentity
        // With less motion only the shadow answers.
        if !Feel.on { } else if down { t = CATransform3DMakeScale(1.05, 0.90, 1) } else if near { t = CATransform3DScale(CATransform3DMakeTranslation(0, height, 0), 1.05, 1.05, 1) }
        CATransaction.begin()
        CATransaction.setAnimationDuration(Feel.on ? 0.16 : 0)
        ground.opacity = near || down ? 0.75 : 0
        ground.transform = near && !down ? CATransform3DMakeScale(0.94, 0.94, 1) : CATransform3DIdentity
        CATransaction.setDisableActions(true)
        body.transform = t
        CATransaction.commit()
        guard Feel.on else { return }
        let a = CASpringAnimation(keyPath: "transform")
        a.fromValue = NSValue(caTransform3D: was); a.toValue = NSValue(caTransform3D: t)
        a.stiffness = down ? 1800 : 460; a.damping = down ? 70 : 18; a.mass = 1
        a.duration = min(a.settlingDuration, 0.7)
        body.add(a, forKey: "touch")
    }
}

/// Things at different heights shift by different amounts as you look from another side, which is what makes them stand off the page.
protocol Drifts: NSView {
    /// Where the pointer is in the window, from -1 to 1 each way, up and right being positive. Zero when it has left.
    func drift(_ p: CGPoint)
}
extension CALayer {
    /// Moves everything in this layer without touching what each of them is doing.
    func shift(_ x: CGFloat, _ y: CGFloat) {
        CATransaction.begin()
        CATransaction.setAnimationDuration(Feel.on ? 0.3 : 0)
        CATransaction.setAnimationTimingFunction(.init(name: .easeOut))
        sublayerTransform = CATransform3DMakeTranslation(x, y, 0)
        CATransaction.commit()
    }
}

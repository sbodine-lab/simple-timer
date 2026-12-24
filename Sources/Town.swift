import AppKit

/// What time and season it is in the town. It follows the clock on your Mac.
struct Weather: Equatable {
    enum Light { case dawn, day, dusk, night }
    var light: Light, snow: Bool, leaf: String, holiday: Holiday?
    /// Rain on some days in spring and autumn. The same all day.
    var rain = false
    /// What drifts through the air.
    enum Air { case none, petals, leaves, fireflies }
    var air = Air.none
    /// How far the moon is through its month, 0 to 1. Full at a half.
    var moon = 0.5
    var festive: Bool { holiday == .christmas }
    static let snowyDay = { var w = Weather(); w.light = .day; w.snow = true; return w }()
    /// The tests set the clock.
    static var clock: () -> Date = Date.init

    init(_ date: Date = Weather.clock(), calendar: Calendar = .current, holiday: Holiday? = nil) {
        self.holiday = holiday
        let hour = Double(calendar.component(.hour, from: date)) + Double(calendar.component(.minute, from: date)) / 60
        let winter = cos(2 * .pi * Double((calendar.ordinality(of: .day, in: .year, for: date) ?? 1) + 10) / 365)
        // Close to what the sun does in the middle of the northern half, without asking where you are.
        let rise = 7 + winter, set = 19.2 - 2.2 * winter
        light = hour < rise - 0.6 || hour > set + 0.6 ? .night : hour < rise + 0.9 ? .dawn : hour > set - 0.9 ? .dusk : .day
        let month = calendar.component(.month, from: date)
        snow = holiday == .christmas || [12, 1, 2].contains(month)
        leaf = [4, 5].contains(month) ? "oak-p" : [10, 11].contains(month) ? "oak-f" : "oak"
        let day = Int(calendar.startOfDay(for: date).timeIntervalSince1970 / 86400)
        rain = !snow && holiday == nil && [3, 4, 5, 9, 10, 11].contains(month) && (day &* 7919 + 13) % 6 == 0
        air = rain || snow ? .none : [4, 5].contains(month) ? .petals : [10, 11].contains(month) ? .leaves : [6, 7, 8].contains(month) && light == .night ? .fireflies : .none
        let since = date.timeIntervalSince1970 - 947_182_440 // a new moon in January 2000
        moon = (since / 2_551_442.9).truncatingRemainder(dividingBy: 1)
        if moon < 0 { moon += 1 }
    }
    var dark: Bool { light == .night }
    /// From the water at the front up to the top of the sky.
    var colors: [NSColor] {
        guard rain else { return clear }
        let grey = dark ? NSColor(srgbRed: 0.14, green: 0.17, blue: 0.27, alpha: 1) : NSColor(srgbRed: 0.66, green: 0.73, blue: 0.79, alpha: 1)
        return clear.map { $0.blended(withFraction: 0.55, of: grey) ?? $0 }
    }
    private var clear: [NSColor] {
        func c(_ r: Double, _ g: Double, _ b: Double) -> NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: 1) }
        switch light {
        case .night: return [c(0.10, 0.16, 0.34), c(0.16, 0.24, 0.46), c(0.24, 0.27, 0.52), c(0.07, 0.09, 0.23)]
        case .dawn: return [c(0.52, 0.76, 0.87), c(0.70, 0.86, 0.92), c(1.0, 0.86, 0.80), c(0.76, 0.80, 0.97)]
        case .dusk: return [c(0.38, 0.45, 0.72), c(0.60, 0.55, 0.78), c(1.0, 0.70, 0.60), c(0.44, 0.37, 0.66)]
        case .day: return snow ? [c(0.55, 0.77, 0.87), c(0.72, 0.87, 0.93), c(0.94, 0.97, 1.0), c(0.76, 0.87, 0.97)]
                               : [c(0.42, 0.76, 0.88), c(0.62, 0.86, 0.93), c(0.90, 0.97, 1.0), c(0.60, 0.82, 0.98)]
        }
    }
    var ink: NSColor { light == .night || light == .dusk ? .white : NSColor(srgbRed: 0.13, green: 0.18, blue: 0.32, alpha: 1) }
}

/// The pictures the town is made of, from Art/make-town.py.
enum TownArt {
    private static let folder: URL = {
        let inApp = Bundle.main.resourceURL?.appendingPathComponent("town")
        if let inApp, FileManager.default.fileExists(atPath: inApp.path) { return inApp }
        return URL(fileURLWithPath: "Art/town")
    }()
    private static var ready: [String: CGImage] = [:], tops: [String: CGRect] = [:]
    private static let lock = NSLock()

    /// How many units wide a picture is, and how high above the ground its middle sits. The same numbers as in make-town.py.
    static func span(_ name: String) -> CGFloat {
        if name.hasPrefix("car") || name.hasPrefix("taxi") { return 1.2 }
        if name.hasPrefix("oak") || ["pine", "litpine", "lamp"].contains(name) { return 1.9 }
        if name.hasPrefix("villa") || ["site", "bigtree"].contains(name) { return 3.6 }
        return ["hq": 5.4, "campus": 4.2, "ground": 7.8, "sleigh": 4.6][name] ?? 3.1
    }
    static func middle(_ name: String) -> CGFloat { name.hasPrefix("car") || name.hasPrefix("taxi") ? 0.15 : 0.82 }

    static func image(_ name: String, _ w: Weather) -> CGImage? {
        let key = name + (w.snow || w.dark ? "~" : "") + (w.snow ? "s" : "") + (w.dark ? "n" : "")
        lock.lock(); let have = ready[key]; lock.unlock()
        if let have { return have }
        for file in [key, name + (w.dark ? "~n" : ""), name] {
            for kind in ["heic", "png"] {
                guard let s = CGImageSourceCreateWithURL(folder.appendingPathComponent("\(file).\(kind)") as CFURL, nil),
                      let i = CGImageSourceCreateImageAtIndex(s, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) else { continue }
                lock.lock(); ready[key] = i; lock.unlock()
                return i
            }
        }
        return nil
    }
    /// Has everything on hand before the tab is opened, without holding anything up.
    static func warm(_ names: Set<String>, _ w: Weather) { DispatchQueue.global(qos: .utility).async { for n in names { _ = image(n, w) } } }
    static func forget() { lock.lock(); ready = [:]; lock.unlock() }

    /// The part of the picture with something on it, as parts of its size, from the bottom left.
    static func extent(_ name: String, _ w: Weather) -> CGRect {
        if let t = tops[name] { return t }
        guard let i = image(name, w) else { return CGRect(x: 0.25, y: 0.2, width: 0.5, height: 0.5) }
        let n = 64
        var a = [UInt8](repeating: 0, count: n * n)
        CGContext(data: &a, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)?
            .draw(i, in: CGRect(x: 0, y: 0, width: n, height: n))
        var box = CGRect.null
        for y in 0..<n { for x in 0..<n where a[y * n + x] > 60 { box = box.union(CGRect(x: x, y: n - 1 - y, width: 1, height: 1)) } }
        let t = box.isNull ? CGRect(x: 0, y: 0, width: 1, height: 1) : box.applying(.init(scaleX: 1 / CGFloat(n), y: 1 / CGFloat(n)))
        tops[name] = t
        return t
    }
    /// The colour of one spot, so what is drawn in code matches what was made in 3D.
    static func color(_ name: String, _ w: Weather, x: CGFloat, y: CGFloat) -> CGColor? {
        guard let i = image(name, w), let cut = i.cropping(to: CGRect(x: CGFloat(i.width) * x, y: CGFloat(i.height) * (1 - y), width: 2, height: 2)) else { return nil }
        var p = [UInt8](repeating: 0, count: 4)
        CGContext(data: &p, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?
            .draw(cut, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return CGColor(srgbRed: CGFloat(p[0]) / 255, green: CGFloat(p[1]) / 255, blue: CGFloat(p[2]) / 255, alpha: 1)
    }
}

/// Things that join the town by themselves as it grows.
struct Extra {
    var id: String, words: String, at: Int
    static let all = [Extra(id: "car", words: "the first car", at: 1), Extra(id: "boat", words: "a sailboat", at: 3), Extra(id: "isle", words: "a lighthouse", at: 6),
                      Extra(id: "whale", words: "a whale", at: 12), Extra(id: "blimp", words: "a blimp", at: 20), Extra(id: "rocket", words: "a rocket", at: 35)]
}

/// The town as a small living island. Every session is a building, longer ones are bigger, and it is day, night or snowing when it is for you.
/// Pan with two fingers or by dragging, pinch to come closer, double-click to come close and go back.
/// Everything that moves is handed to the screen once, so the app itself does nothing while you watch.
final class TownScene: NSView {
    typealias Thing = (icon: String, flag: Bool, session: Session?)
    private let things: [Thing], weather: Weather, best: Int
    private let world = CALayer(), back = CALayer()
    private var buildings: [(layer: CALayer, name: String, spot: CGPoint, scale: CGFloat, thing: Thing, high: CGFloat)] = []
    private var rising: CALayer?, risingName = ""
    private var pip: CALayer?, ship: CALayer?, sleigh: CALayer?, tree: CALayer?
    /// What to say about a building, and what happens on a click.
    var ink: NSColor { weather.ink }
    var words: ((Session) -> (String, String))?, onTap: ((Sfx) -> Void)?
    private let bubble = Bubble()
    private var shown: Int?

    /// Points for one unit of the 3D world before zooming.
    private static let unit: CGFloat = 40
    private static let block: CGFloat = 5.4
    static func flat(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat = 0) -> CGPoint { // the camera of make-town.py
        CGPoint(x: (0.866 * x + 0.5 * y) * unit, y: (-0.227 * x + 0.393 * y + 0.891 * z) * unit)
    }
    private static func depth(_ x: CGFloat, _ y: CGFloat) -> CGFloat { -y * 10 + x * 0.01 }
    static var moves: Bool { Stage.moves && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    // MARK: Where things go

    /// Blocks wrap around the ones before, so nothing ever moves once it stands.
    private static func block(_ k: Int) -> (Int, Int) {
        var n = 0
        while (n + 1) * (n + 1) <= k { n += 1 }
        let i = k - n * n
        return i < n ? (n, i) : (i - n, n)
    }
    static func plot(_ k: Int) -> CGPoint {
        let b = block(k / 4), p = [(-1, -1), (1, -1), (-1, 1), (1, 1)][k % 4]
        return CGPoint(x: CGFloat(b.0) * block + CGFloat(p.0) * 1.04, y: CGFloat(b.1) * block + CGFloat(p.1) * 1.04)
    }
    /// Short sessions put up something small, long ones something grand.
    static func piece(_ icon: String, seconds: Double, seed: Int) -> (name: String, scale: CGFloat) {
        let size = seconds < 1490 ? 0 : seconds < 2690 ? 1 : 2
        switch icon {
        case "home": return (["cottage", "home", "villa"][size] + ["", "-b", "-h"][abs(seed) % 3], 1)
        case "bank": return (["branch", "bank", "hq"][size], 1)
        case "school": return (["schoolhouse", "school", "campus"][size], 1)
        default: return (icon, [0.82, 1, 1.16][size])
        }
    }
    private static func piece(_ t: Thing) -> (name: String, scale: CGFloat) {
        guard let s = t.session else { return (t.icon, 1) }
        return piece(s.icon, seconds: s.seconds, seed: Int(s.at.timeIntervalSince1970))
    }
    static func names(_ things: [Thing], _ w: Weather) -> Set<String> {
        Set(things.map { piece($0).name } + ["ground", w.leaf, "pine", "lamp", "site", "cloud"] + (w.holiday?.pieces ?? []))
    }

    // MARK: Building it

    /// `rising` is what the running session is putting up. `fresh` is how many arrived since you last looked.
    /// `glad` is for a day that is done: a rainbow over the island, or northern lights at night.
    init(_ things: [Thing], best: Int, size: NSSize, weather: Weather = Weather(), pip face: NSImage?, rising: (icon: String, seconds: Double)?, fresh: Int = 0, glad: Bool = false) {
        self.things = things; self.weather = weather; self.best = best
        super.init(frame: NSRect(origin: .zero, size: size))
        widthAnchor.constraint(equalToConstant: size.width).isActive = true
        heightAnchor.constraint(equalToConstant: size.height).isActive = true
        wantsLayer = true
        layer!.masksToBounds = true
        layer!.cornerRadius = 24
        layer!.cornerCurve = .continuous
        CATransaction.begin(); CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        back.frame = bounds
        layer!.addSublayer(back)
        world.anchorPoint = .zero
        layer!.addSublayer(world)
        makeSky(glad)
        makeLand()
        fit()
        for (k, t) in things.enumerated() { addBuilding(k, t) }
        makeNext(face, rising)
        makeLife()
        makeNeighbours()
        if weather.festive { makeChristmas() } else if let h = weather.holiday { dressUp(h) }
        world.sublayers?.sort { $0.zPosition < $1.zPosition } // back to front
        if Self.moves { makeAir() }
        addSubview(bubble)
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("\(things.count) built")
        if fresh > 0, Self.moves { arrive(min(fresh, 6)) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
        NotificationCenter.default.addObserver(self, selector: #selector(seen), name: NSWindow.didChangeOcclusionStateNotification, object: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    /// Behind other windows, everything stands still.
    @objc private func seen(_ n: Notification) {
        guard let window, n.object as? NSWindow === window, let layer else { return }
        if window.occlusionState.contains(.visible) {
            guard layer.speed == 0 else { return }
            let at = layer.timeOffset
            layer.speed = 1; layer.timeOffset = 0; layer.beginTime = 0
            layer.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) - at
        } else if layer.speed != 0 {
            let at = layer.convertTime(CACurrentMediaTime(), from: nil)
            layer.speed = 0; layer.timeOffset = at
        }
    }

    private func stand(_ name: String, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat = 0, scale: CGFloat = 1) -> CALayer {
        let l = CALayer(), span = TownArt.span(name)
        l.contents = TownArt.image(name, weather)
        l.minificationFilter = .trilinear
        l.bounds = CGRect(x: 0, y: 0, width: span * Self.unit * scale, height: span * Self.unit * scale)
        l.anchorPoint = CGPoint(x: 0.5, y: 0.5 - TownArt.middle(name) * 0.891 / span) // its foot
        l.position = Self.flat(x, y, z)
        l.zPosition = Self.depth(x, y)
        return l
    }

    private func makeSky(_ glad: Bool) {
        let g = CAGradientLayer(), night = weather.dark, size = bounds.size
        g.frame = back.bounds
        g.colors = weather.colors.map(\.cgColor)
        g.locations = [0, 0.6, 0.76, 1]
        g.startPoint = CGPoint(x: 0.5, y: 0); g.endPoint = CGPoint(x: 0.5, y: 1)
        back.addSublayer(g)
        var dice = Dice(7)
        if glad { reward() }
        if night, !weather.rain {
            for part in 0..<2 {
                let s = CAShapeLayer(), p = CGMutablePath()
                for _ in 0..<16 {
                    let r = CGFloat(dice.roll(0.5, 1.2))
                    p.addEllipse(in: CGRect(x: CGFloat(dice.roll(0, 1)) * size.width, y: size.height * CGFloat(dice.roll(0.78, 1)), width: r * 2, height: r * 2))
                }
                s.path = p; s.fillColor = NSColor.white.cgColor; s.opacity = 0.75
                back.addSublayer(s)
                if part == 1 { move(s, "opacity", [0.75, 0.2, 0.75], 5) }
            }
            // A shooting star, now and then.
            let s = CAGradientLayer()
            s.colors = [NSColor.white.withAlphaComponent(0).cgColor, NSColor.white.cgColor]
            s.startPoint = CGPoint(x: 0, y: 0.5); s.endPoint = CGPoint(x: 1, y: 0.5)
            s.bounds = CGRect(x: 0, y: 0, width: 46, height: 1.6)
            s.cornerRadius = 0.8
            s.setAffineTransform(CGAffineTransform(rotationAngle: -0.42))
            s.position = CGPoint(x: size.width * 0.3, y: size.height * 0.93)
            s.opacity = 0
            back.addSublayer(s)
            move(s, "opacity", [0, 0, 1, 0, 0], 23, times: [0, 0.5, 0.512, 0.535, 1], straight: true)
            move(s, "position", [CGPoint(x: size.width * 0.22, y: size.height * 0.96), CGPoint(x: size.width * 0.22, y: size.height * 0.96), CGPoint(x: size.width * 0.52, y: size.height * 0.83), CGPoint(x: size.width * 0.52, y: size.height * 0.83)].map { NSValue(point: $0) }, 23, times: [0, 0.5, 0.535, 1], straight: true)
        }
        let sun = CALayer(), r: CGFloat = 17
        sun.frame = CGRect(x: size.width - 74, y: size.height - 66, width: r * 2, height: r * 2)
        sun.cornerRadius = r
        sun.backgroundColor = (night ? NSColor(srgbRed: 1, green: 0.96, blue: 0.86, alpha: 1) : NSColor(srgbRed: 1, green: weather.light == .day ? 0.90 : 0.80, blue: weather.light == .day ? 0.62 : 0.58, alpha: 1)).cgColor
        sun.shadowColor = sun.backgroundColor; sun.shadowOpacity = 0.8; sun.shadowRadius = 16; sun.shadowOffset = .zero
        if night { sun.mask = Self.moon(weather.moon, r) }
        if weather.rain { sun.opacity = 0 }
        back.addSublayer(sun)
        for (i, y) in [0.86, 0.75].enumerated() {
            let c = CALayer(), w: CGFloat = i == 0 ? 120 : 84
            c.contents = TownArt.image("cloud", weather)
            c.bounds = CGRect(x: 0, y: 0, width: w, height: w)
            c.position = CGPoint(x: size.width * (i == 0 ? 0.62 : 0.2), y: size.height * y)
            c.opacity = night ? 0.35 : 0.9
            back.addSublayer(c)
            move(c, "position.x", [-w, size.width + w], i == 0 ? 95 : 140, ahead: i == 0 ? 55 : 45)
        }
        let waves = CAShapeLayer(), p = CGMutablePath()
        for _ in 0..<12 {
            let x = CGFloat(dice.roll(0.03, 0.93)) * size.width, y = CGFloat(dice.roll(0.03, 0.55)) * size.height
            p.move(to: CGPoint(x: x, y: y)); p.addQuadCurve(to: CGPoint(x: x + 13, y: y), control: CGPoint(x: x + 6.5, y: y + 5))
        }
        waves.path = p; waves.fillColor = nil; waves.strokeColor = NSColor.white.cgColor; waves.lineWidth = 1.6; waves.lineCap = .round; waves.opacity = night ? 0.16 : 0.5
        back.addSublayer(waves)
        move(waves, "opacity", night ? [0.16, 0.06, 0.16] : [0.5, 0.2, 0.5], 6)
    }

    /// The lit part of the moon, as it is tonight. A thin glow of the rest stays, so it is never quite gone.
    private static func moon(_ phase: Double, _ r: CGFloat) -> CALayer {
        let m = CALayer(), all = CAShapeLayer(), lit = CAShapeLayer(), p = CGMutablePath(), room = CGRect(x: -40, y: -40, width: r * 2 + 80, height: r * 2 + 80)
        all.path = CGPath(ellipseIn: CGRect(x: 0, y: 0, width: r * 2, height: r * 2), transform: nil)
        all.fillColor = NSColor.black.withAlphaComponent(0.16).cgColor
        let wax = phase < 0.5, bend = cos(2 * .pi * phase) // 1 new, -1 full
        for i in 0...40 { // the round edge, then back along the shadow
            let a = CGFloat(i) / 40 * .pi - .pi / 2, q = CGPoint(x: r + (wax ? 1 : -1) * r * cos(a), y: r + r * sin(a))
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        for i in 0...40 { let a = .pi / 2 - CGFloat(i) / 40 * .pi; p.addLine(to: CGPoint(x: r + (wax ? 1 : -1) * r * cos(a) * CGFloat(bend), y: r + r * sin(a))) }
        p.closeSubpath()
        lit.path = p; lit.fillColor = NSColor.black.cgColor
        if abs(phase - 0.5) < 0.06 { // full enough to have its glow
            let glow = CAShapeLayer(); glow.path = CGPath(rect: room, transform: nil); glow.fillColor = NSColor.black.cgColor; m.addSublayer(glow)
        }
        m.addSublayer(all); m.addSublayer(lit)
        return m
    }

    /// The day is done, and the sky knows it.
    private func reward() {
        let size = bounds.size
        if weather.dark {
            for i in 0..<3 {
                let l = CALayer()
                l.contents = Self.curtain(i)
                l.frame = CGRect(x: -30, y: size.height * (0.52 + 0.05 * CGFloat(i)), width: size.width + 60, height: size.height * 0.48)
                l.opacity = 0.8
                back.addSublayer(l)
                move(l, "opacity", [0.8, 0.35, 0.8], 7 + Double(i) * 2, ahead: Double(i) * 3)
                move(l, "position.x", [l.position.x - 18, l.position.x + 18, l.position.x - 18], 16 + Double(i) * 5)
            }
        } else {
            let mid = CGPoint(x: size.width * 0.46, y: size.height * 0.40), bow = CALayer(), fade = CAGradientLayer()
            bow.frame = back.bounds; fade.frame = back.bounds
            fade.colors = [NSColor.clear.cgColor, NSColor.black.cgColor]
            fade.startPoint = CGPoint(x: 0.5, y: 0.42); fade.endPoint = CGPoint(x: 0.5, y: 0.62)
            bow.mask = fade
            back.addSublayer(bow)
            for (i, c) in [(1.0, 0.45, 0.48), (1.0, 0.70, 0.42), (1.0, 0.90, 0.52), (0.52, 0.86, 0.60), (0.45, 0.72, 0.98), (0.70, 0.58, 0.95)].enumerated() {
                let l = CAShapeLayer(), p = CGMutablePath()
                p.addArc(center: mid, radius: size.width * 0.43 - CGFloat(i) * 6, startAngle: 0, endAngle: .pi, clockwise: false)
                l.path = p; l.fillColor = nil; l.lineWidth = 6.4
                l.strokeColor = NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: 1).cgColor
                l.opacity = 0.5
                bow.addSublayer(l)
            }
        }
    }

    /// One curtain of northern lights: bright along a waving foot, fading upward in faint folds.
    private static func curtain(_ n: Int) -> CGImage {
        let w = 240, h = 160, tint = [(0.30, 0.95, 0.70), (0.35, 0.80, 0.95), (0.70, 0.50, 0.98)][n]
        let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let p = c.data!.assumingMemoryBound(to: UInt8.self)
        for x in 0..<w {
            let t = Double(x) / Double(w), foot = 36 + 12 * sin(t * 6 + Double(n) * 1.7) + 5 * sin(t * 13 + Double(n))
            let folds = (0.72 + 0.28 * sin(t * 46 + 5 * sin(t * 7 + Double(n)))) * sin(.pi * min(1, max(0, t)))
            for y in 0..<h {
                let up = (Double(y) - foot) / 95, glow = up < 0 ? exp(-up * up * 160) : exp(-up * 2.6) * max(0, 1 - up)
                let a = 0.5 * folds * glow, at = ((h - 1 - y) * w + x) * 4
                p[at] = UInt8(tint.0 * a * 255); p[at + 1] = UInt8(tint.1 * a * 255); p[at + 2] = UInt8(tint.2 * a * 255); p[at + 3] = UInt8(a * 255)
            }
        }
        return c.makeImage()!
    }

    /// First and last block in each direction.
    private var land = CGRect.zero
    private func makeLand() {
        let count = things.count / 4 + 1, used = (0..<count).map(Self.block)
        let m = used.map(\.0).max()!, n = used.map(\.1).max()!, b = Self.block
        land = CGRect(x: -b / 2, y: -b / 2, width: CGFloat(m + 1) * b, height: CGFloat(n + 1) * b)
        func slab(_ out: CGFloat, _ round: CGFloat, _ from: CGFloat, _ to: CGFloat, _ color: CGColor, _ z: CGFloat) -> CAShapeLayer {
            let l = CAShapeLayer(), r = land.insetBy(dx: -out, dy: -out), p = CGMutablePath(), steps = to > from ? 8 : 0, u = Self.unit
            for s in 0...steps {
                let up = steps == 0 ? to : from + (to - from) * CGFloat(s) / CGFloat(steps)
                p.addRoundedRect(in: r, cornerWidth: round, cornerHeight: round, transform: CGAffineTransform(a: 0.866 * u, b: -0.227 * u, c: 0.5 * u, d: 0.393 * u, tx: 0, ty: 0.891 * up * u))
            }
            l.path = p; l.fillColor = color; l.zPosition = z
            world.addSublayer(l)
            return l
        }
        func shade(_ c: CGColor, _ k: CGFloat) -> CGColor { let p = c.components!; return CGColor(srgbRed: p[0] * k, green: p[1] * k, blue: p[2] * k, alpha: 1) }
        var sand = weather.snow ? CGColor(srgbRed: 0.95, green: 0.93, blue: 0.89, alpha: 1) : CGColor(srgbRed: 0.98, green: 0.91, blue: 0.76, alpha: 1)
        if weather.dark { sand = weather.snow ? CGColor(srgbRed: 0.40, green: 0.45, blue: 0.62, alpha: 1) : CGColor(srgbRed: 0.42, green: 0.42, blue: 0.54, alpha: 1) }
        // The middle of the front left plot.
        let at = Self.flat(-1.04, -1.04, -0.82), wide = 7.8 * Self.unit
        let grass = TownArt.color("ground", weather, x: 0.5 + at.x / wide, y: 0.5 + at.y / wide) ?? sand
        let foam = slab(1.95, 2.4, -0.5, -0.5, NSColor.white.withAlphaComponent(weather.dark ? 0.12 : 0.45).cgColor, -720)
        move(foam, "opacity", [1, 0.45, 1], 5)
        _ = slab(1.55, 2.1, -0.5, -0.5, NSColor.white.withAlphaComponent(weather.dark ? 0.16 : 0.6).cgColor, -715)
        _ = slab(1.25, 1.9, -0.5, -0.24, shade(sand, 0.86), -710)
        _ = slab(1.25, 1.9, -0.24, -0.24, sand, -705)
        _ = slab(0.72, 1.4, -0.26, -0.12, shade(grass, 0.88), -700)
        _ = slab(0.72, 1.4, -0.12, -0.12, grass, -695)

        var dice = Dice(11)
        func tree(_ x: CGFloat, _ y: CGFloat) {
            let s = CGFloat(dice.roll(0.8, 1.15))
            shadow(x, y, 0.42 * s, z: -0.1)
            world.addSublayer(stand(dice.roll(0, 1) < (weather.festive ? 0.6 : 0.45) ? weather.festive ? "litpine" : "pine" : weather.leaf, x, y, -0.1, scale: s))
        }
        for k in 0..<count {
            let (i, j) = Self.block(k), x = CGFloat(i) * b, y = CGFloat(j) * b
            let g = stand("ground", x, y)
            g.zPosition = -600 + Self.depth(x, y) * 0.1
            world.addSublayer(g)
            for (dx, dy) in [(-2.2, -2.2), (2.2, 2.2), (2.2, -2.2)] {
                world.addSublayer(stand("lamp", x + dx, y + dy, -0.05, scale: 0.9))
                if weather.dark { glow(x + dx, y + dy) }
            }
        }
        // Woods where nobody has built yet.
        for i in 0...m { for j in 0...n where !used.contains(where: { $0 == (i, j) }) {
            for _ in 0..<9 { tree(CGFloat(i) * b + CGFloat(dice.roll(-2.2, 2.2)), CGFloat(j) * b + CGFloat(dice.roll(-2.2, 2.2))) }
        } }
        let r = land.insetBy(dx: -0.4, dy: -0.4)
        for x in stride(from: r.minX + 0.6, through: r.maxX - 0.6, by: 1.15) {
            if dice.roll(0, 1) < 0.75 { tree(x + CGFloat(dice.roll(-0.25, 0.25)), r.maxY) }
            if dice.roll(0, 1) < 0.3 { tree(x + CGFloat(dice.roll(-0.25, 0.25)), r.minY) }
        }
        for y in stride(from: r.minY + 0.8, through: r.maxY - 0.8, by: 1.2) {
            if weather.holiday != nil, abs(y - land.midY) < 1.3 { continue } // room for the big tree and the snowman
            if dice.roll(0, 1) < 0.7 { tree(r.minX, y) }
            if dice.roll(0, 1) < 0.35 { tree(r.maxX, y) }
        }
    }

    private static func soft(_ color: NSColor, _ stops: [CGFloat]) -> CGImage {
        let c = CGContext(data: nil, width: 96, height: 96, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let g = CGGradient(colorsSpace: nil, colors: stops.map { color.withAlphaComponent($0).cgColor } as CFArray, locations: nil)!
        c.drawRadialGradient(g, startCenter: CGPoint(x: 48, y: 48), startRadius: 0, endCenter: CGPoint(x: 48, y: 48), endRadius: 48, options: [])
        return c.makeImage()!
    }
    private static let dim = soft(NSColor(srgbRed: 0.10, green: 0.14, blue: 0.30, alpha: 1), [0.42, 0.34, 0]), warmth = soft(NSColor(srgbRed: 1, green: 0.80, blue: 0.45, alpha: 1), [0.75, 0.28, 0])
    @discardableResult
    private func shadow(_ x: CGFloat, _ y: CGFloat, _ half: CGFloat, z: CGFloat = 0) -> CALayer {
        let l = CALayer(), u = Self.unit
        l.contents = Self.dim
        l.bounds = CGRect(x: 0, y: 0, width: half * 2, height: half * 2)
        l.setAffineTransform(CGAffineTransform(a: 0.866 * u, b: -0.227 * u, c: 0.5 * u, d: 0.393 * u, tx: 0, ty: 0))
        l.position = Self.flat(x + 0.06, y - 0.06, z)
        l.zPosition = -300
        l.opacity = weather.dark ? 0.8 : 0.55
        world.addSublayer(l)
        return l
    }
    private func glow(_ x: CGFloat, _ y: CGFloat) {
        for (z, w, h, a) in [(0.0, 2.6, 1.3, 0.55), (0.72, 0.9, 0.9, 0.8)] {
            let l = CALayer()
            l.contents = Self.warmth
            l.bounds = CGRect(x: 0, y: 0, width: CGFloat(w) * Self.unit, height: CGFloat(h) * Self.unit)
            l.position = Self.flat(x, y, CGFloat(z))
            l.zPosition = z == 0 ? -250 : Self.depth(x, y) + 0.1
            l.opacity = Float(a)
            world.addSublayer(l)
        }
    }

    private func addBuilding(_ k: Int, _ t: Thing) {
        let at = Self.plot(k), (name, scale) = Self.piece(t)
        shadow(at.x, at.y, (name == "balloon" ? 0.6 : 1.25) * scale)
        let l = stand(name, at.x, at.y, scale: scale)
        if t.flag {
            let f = CALayer(), side = 3.1 * Self.unit
            f.contents = TownArt.image("flag", weather)
            f.minificationFilter = .trilinear
            f.frame = CGRect(x: l.bounds.width / 2 - side / 2, y: l.bounds.height * l.anchorPoint.y - side * (0.5 - 0.82 * 0.891 / 3.1), width: side, height: side)
            l.addSublayer(f)
        }
        world.addSublayer(l)
        if name == "balloon" { move(l, "position.y", [l.position.y + 6, l.position.y + 26, l.position.y + 6], 9) }
        buildings.append((l, name, at, scale, t, TownArt.extent(name, weather).maxY))
    }

    /// The plot for the next one: Pip waits there, and while you work it goes up floor by floor.
    private func makeNext(_ face: NSImage?, _ next: (icon: String, seconds: Double)?) {
        let at = Self.plot(things.count)
        var stands = at
        if let next {
            let (name, scale) = Self.piece(next.icon, seconds: next.seconds, seed: things.count)
            world.addSublayer(stand("site", at.x, at.y))
            let l = stand(name, at.x, at.y, scale: scale), m = CALayer()
            l.zPosition += 0.1
            m.backgroundColor = NSColor.black.cgColor
            l.mask = m
            world.addSublayer(l)
            rising = l; risingName = name
            progress(0)
            stands = CGPoint(x: at.x - 0.35, y: at.y - 1.05)
        }
        guard let face, let picture = face.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
        shadow(stands.x, stands.y, 0.42)
        let p = CALayer(), side = 1.15 * Self.unit
        p.contents = picture
        p.minificationFilter = .trilinear
        p.bounds = CGRect(x: 0, y: 0, width: side, height: side)
        p.anchorPoint = CGPoint(x: 0.5, y: 0.06)
        p.position = Self.flat(stands.x, stands.y)
        p.zPosition = Self.depth(stands.x, stands.y) + 0.2
        world.addSublayer(p)
        pip = p
        nest = p.position; standing = p.zPosition
        idle()
    }
    /// A little hop now and then while waiting.
    private func idle() {
        guard let p = pip else { return }
        let y = p.position.y
        move(p, "position.y", [y, y, y + 9, y, y + 4, y], 6, times: [0, 0.86, 0.90, 0.94, 0.97, 1])
    }
    /// How much of the session is done.
    func progress(_ part: Double) {
        guard let rising, let mask = rising.mask else { return }
        let e = TownArt.extent(risingName, weather), h = rising.bounds.height, part = CGFloat(max(0, min(1, part)))
        CATransaction.begin(); CATransaction.setDisableActions(true)
        mask.frame = CGRect(x: 0, y: 0, width: rising.bounds.width, height: h * (e.minY + e.height * (0.1 + 0.9 * part)))
        CATransaction.commit()
    }

    // MARK: Life

    /// Hands one endless movement to the screen. It picks up where it would have been, so a redrawn town does not jump.
    private func move(_ l: CALayer, _ key: String, _ values: [Any], _ seconds: Double, ahead: Double = 0, times: [NSNumber]? = nil, straight: Bool = false, jumps: Bool = false) {
        guard Self.moves else { return }
        let a = CAKeyframeAnimation(keyPath: key)
        a.values = values
        a.keyTimes = times
        a.duration = seconds
        a.repeatCount = .infinity
        a.timeOffset = (CACurrentMediaTime() + ahead).truncatingRemainder(dividingBy: seconds)
        if jumps { a.calculationMode = .discrete } else if values.count > 2, !straight { a.timingFunctions = values.dropFirst().map { _ in .init(name: .easeInEaseOut) } }
        a.preferredFrameRateRange = .init(minimum: 24, maximum: 60, preferred: 60)
        l.add(a, forKey: key)
    }

    private func has(_ id: String) -> Bool { best >= Extra.all.first { $0.id == id }!.at }
    private func makeLife() {
        let mid = CGPoint(x: land.midX, y: land.midY)
        if has("car") {
            for k in 0..<min(8, (things.count + 3) / 4) { // one keeps circling each block, on the right side of the road
                let (i, j) = Self.block(k), x = CGFloat(i) * Self.block, y = CGFloat(j) * Self.block, d: CGFloat = 2.5, kind = k % 2 == 0 ? "taxi" : "car"
                let corners = [(-d, -d), (-d, d), (d, d), (d, -d), (-d, -d)].map { CGPoint(x: x + $0.0, y: y + $0.1) }
                let c = stand("\(kind)0", x, y - d, -0.1)
                if weather.dark { c.shadowColor = NSColor(srgbRed: 1, green: 0.85, blue: 0.5, alpha: 1).cgColor; c.shadowOpacity = 0.5; c.shadowRadius = 5; c.shadowOffset = .zero }
                world.addSublayer(c)
                let lap = 21.0 + Double(k % 3), ahead = Double(k) * 6.1
                move(c, "position", corners.map { NSValue(point: Self.flat($0.x, $0.y, -0.1)) }, lap, ahead: ahead, straight: true)
                move(c, "zPosition", corners.map { Self.depth($0.x, $0.y) }, lap, ahead: ahead, straight: true)
                move(c, "contents", [1, 0, 3, 2].compactMap { TownArt.image("\(kind)\($0)", weather) }, lap, ahead: ahead, times: [0, 0.25, 0.5, 0.75, 1], jumps: true)
            }
        }
        if has("boat") {
            let y = land.minY - 2.9, from = land.minX - 8, to = land.maxX + 8
            let b = stand("boat", land.minX + 0.4, y, -0.5, scale: 0.9)
            world.addSublayer(b)
            move(b, "position", [NSValue(point: Self.flat(from, y, -0.5)), NSValue(point: Self.flat(to, y, -0.5))], Double(to - from) * 2.6)
        }
        if has("isle") {
            let x = mid.x + land.width * 0.13, y = land.maxY + 3.9
            world.addSublayer(stand("isle", x, y, -0.2, scale: 0.95))
            if weather.dark { // its beam sweeps by
                let g = CALayer(), at = Self.flat(x, y, 1.15)
                g.contents = Self.warmth
                g.bounds = CGRect(x: 0, y: 0, width: 5.5 * Self.unit, height: 1.1 * Self.unit)
                g.position = at
                g.zPosition = Self.depth(x, y) + 0.1
                world.addSublayer(g)
                move(g, "opacity", [0.15, 0.85, 0.15], 4)
                move(g, "transform.scale.x", [0.25, 1, 0.25], 4)
            }
        }
        if has("whale") {
            let at = Self.flat(land.maxX + 3.6, land.minY - 1.3, -0.5), side = 3.1 * Self.unit * 0.8, pool = CALayer(), w = CALayer()
            pool.masksToBounds = true // the water hides what is under it
            pool.frame = CGRect(x: at.x - side / 2, y: at.y - 4, width: side, height: side)
            pool.zPosition = 600
            w.contents = TownArt.image("whale", weather)
            w.minificationFilter = .trilinear
            w.frame = CGRect(x: 0, y: -side * 0.26, width: side, height: side)
            pool.addSublayer(w)
            world.addSublayer(pool)
            let y = w.position.y
            move(w, "position.y", [y - side, y - side, y, y - 4, y, y - side, y - side], 24, ahead: 8, times: [0, 0.3, 0.38, 0.5, 0.62, 0.72, 1])
        }
        if has("blimp") {
            let y = land.maxY + 0.6, from = land.minX - 9, to = land.maxX + 9
            let b = stand("blimp", mid.x, y, 2.9)
            b.zPosition = 700
            world.addSublayer(b)
            move(b, "position", [NSValue(point: Self.flat(from, y, 2.9)), NSValue(point: Self.flat(to, y, 2.9))], Double(to - from) * 3.6, ahead: 30)
        }
        if has("rocket") {
            let x = land.minX - 3.1, y = mid.y + 1.6
            world.addSublayer(stand("rocket", x, y, -0.2))
            let s = stand("ship", x, y, -0.2)
            world.addSublayer(s)
            ship = s
        }
    }

    /// The big tree by the water, a snowman across from it, and Santa coming over every so often.
    private func makeChristmas() {
        let far = min(2.4, max(1, 0.9 / whole)), y = land.midY // bigger as the island gets bigger, to still be seen
        shadow(land.minX - 0.42, y, 0.8, z: -0.1)
        let t = stand("bigtree", land.minX - 0.42, y, -0.1, scale: min(1.35, far))
        world.addSublayer(t)
        tree = t
        if weather.dark {
            let g = CALayer()
            g.contents = Self.warmth
            g.bounds = CGRect(x: 0, y: 0, width: 4.4 * Self.unit, height: 3.4 * Self.unit)
            g.position = Self.flat(land.minX - 0.42, y, 1)
            g.zPosition = -249
            g.opacity = 0.5
            world.addSublayer(g)
            move(g, "opacity", [0.5, 0.3, 0.5], 3.4)
        }
        shadow(land.maxX + 0.36, y, 0.42, z: -0.1)
        world.addSublayer(stand("snowman", land.maxX + 0.36, y, -0.1, scale: 0.95))
        var up: CGFloat = 3.3 + 0.35 * far + max(0, land.height - 5) * 0.35, from = land.minX - 7 * far, to = land.maxX + 7 * far
        let s = stand("sleigh", land.midX - 1.2, y, up, scale: far)
        s.zPosition = 750
        world.addSublayer(s)
        sleigh = s
        // In a low window, just under the top of the sky.
        let over = s.frame.insetBy(dx: 0, dy: s.frame.height * 0.24).applying(place(scale, look)).maxY - (bounds.height - 6)
        if over > 0 { up -= over / (Self.flat(0, 0, 1).y - Self.flat(0, 0).y) / place(scale, look).d; s.position = Self.flat(land.midX - 1.2, y, up) }
        let trip = [0.0, 0.25, 0.5, 0.75, 1].map { k in NSValue(point: Self.flat(from + (to - from) * k, y, up + (k == 0.25 ? 0.3 : k == 0.75 ? -0.2 : 0))) }
        move(s, "position", trip + [trip.last!], 38, ahead: 38 - CACurrentMediaTime().truncatingRemainder(dividingBy: 38) + 4, times: [0, 0.16, 0.32, 0.48, 0.64, 1], straight: true)
    }

    /// The other days of the year.
    private func dressUp(_ h: Holiday) {
        let far = min(1.9, max(1, 0.8 / whole)), y = land.midY
        func put(_ name: String, _ x: CGFloat, _ k: CGFloat) -> CALayer {
            shadow(x, y, 0.7 * k, z: -0.1)
            let l = stand(name, x, y, -0.1, scale: k)
            world.addSublayer(l)
            return l
        }
        let left = land.minX - 0.42, right = land.maxX + 0.36
        switch h {
        case .halloween:
            tree = put("pumpkin", left, min(1.2, far))
            if weather.dark { let g = CALayer(); g.contents = Self.warmth; g.bounds = CGRect(x: 0, y: 0, width: 3.4 * Self.unit, height: 1.8 * Self.unit); g.position = Self.flat(left, y, 0.1); g.zPosition = -249; g.opacity = 0.6; world.addSublayer(g); move(g, "opacity", [0.6, 0.35, 0.6], 2.6) }
            for i in 0..<2 { // two ghosts, in no hurry
                let g = stand("ghost", land.midX, y, 0.5, scale: 0.8 * far)
                g.zPosition = 720; g.opacity = 0.85
                world.addSublayer(g)
                let a = Self.flat(i == 0 ? land.minX : land.maxX, land.maxY, 0.7), b = Self.flat(i == 0 ? land.maxX : land.minX, land.minY + 1, 0.9), m = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 + 26)
                g.position = i == 0 ? Self.flat(land.minX + 0.4, land.maxY, 0.9) : Self.flat(right, land.midY + 1, 0.7)
                move(g, "position", [a, m, b, m, a].map { NSValue(point: $0) }, 34 + Double(i) * 9, ahead: Double(i) * 12)
                move(g, "opacity", [0.85, 0.35, 0.85], 6 + Double(i))
            }
            for i in 0..<3 {
                let b = stand("bat", land.midX, y, 2.8, scale: 0.6 * far)
                b.zPosition = 740
                world.addSublayer(b)
                let from = Self.flat(land.minX - 6 * far, y + CGFloat(i), 3 + CGFloat(i) * 0.4), to = Self.flat(land.maxX + 6 * far, y + CGFloat(i), 3.6 - CGFloat(i) * 0.3)
                b.position = CGPoint(x: from.x + (to.x - from.x) * (0.35 + 0.13 * CGFloat(i)), y: from.y + (to.y - from.y) * 0.4 + CGFloat(i) * 16)
                move(b, "position", (0...8).map { k in let t = CGFloat(k) / 8; return NSValue(point: CGPoint(x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t + (k % 2 == 0 ? 14 : -12))) }, 19 + Double(i) * 4, ahead: Double(i) * 5)
                move(b, "transform.scale.y", [1, 0.55, 1], 0.42)
            }
        case .harvest: tree = put("harvest", left, min(1.2, far))
        case .easter: tree = put("eggs", left, min(1.2, far)); _ = put("eggs", right, 0.7)
        case .valentine:
            for i in 0..<5 {
                let x = land.minX + land.width * [0.1, 0.8, 0.45, 0.95, 0.25][i], z = CGFloat(i) * 0.5 + 1.6, b = stand("heart", x, y, z, scale: (0.55 + 0.1 * CGFloat(i % 3)) * far)
                b.zPosition = 730
                world.addSublayer(b)
                let a = Self.flat(x, y, 0.4), up = CGPoint(x: a.x + 26, y: a.y + bounds.height / whole * 0.8)
                move(b, "position", [NSValue(point: a), NSValue(point: up)], 26 + Double(i) * 3, ahead: Double(i) * 6)
                move(b, "opacity", [0, 1, 1, 0], 26 + Double(i) * 3, ahead: Double(i) * 6, times: [0, 0.08, 0.75, 1], straight: true)
            }
        case .lunar:
            tree = put("lantern", left, min(1.25, far)); _ = put("lantern", right, min(1.1, far))
            for i in 0..<6 {
                let x = land.minX + land.width * [0.1, 0.85, 0.4, 0.65, 0.25, 1][i], b = stand("skylantern", x, y, CGFloat(i) * 0.5 + 2, scale: 0.6 * far)
                b.zPosition = 730
                world.addSublayer(b)
                let a = Self.flat(x, y, 0.6), up = CGPoint(x: a.x + 34, y: a.y + bounds.height / whole * 0.85)
                move(b, "position", [NSValue(point: a), NSValue(point: up)], 32 + Double(i) * 3, ahead: Double(i) * 7)
                move(b, "opacity", [0, 1, 1, 0], 32 + Double(i) * 3, ahead: Double(i) * 7, times: [0, 0.08, 0.8, 1], straight: true)
            }
        case .birthday, .newYear, .july, .christmas: break
        }
        if h.fireworks, weather.light != .day { fireworks() }
    }

    /// Far away over the water, one every few seconds.
    private func fireworks() {
        guard Self.moves else { return }
        let e = CAEmitterLayer(), up = CAEmitterCell(), burst = CAEmitterCell()
        e.frame = back.bounds
        e.emitterPosition = CGPoint(x: bounds.midX, y: bounds.height * 0.55)
        e.emitterSize = CGSize(width: bounds.width * 0.7, height: 1)
        e.emitterShape = .line
        e.renderMode = .additive
        up.birthRate = 0.45; up.lifetime = 1.1
        up.velocity = 118; up.velocityRange = 26; up.emissionLongitude = .pi / 2; up.emissionRange = 0.3
        up.yAcceleration = -36
        up.color = NSColor(white: 0.6, alpha: 1).cgColor; up.redRange = 0.8; up.greenRange = 0.8; up.blueRange = 0.8
        burst.contents = Self.soft(.white, [1, 0.8, 0])
        burst.birthRate = 9000; burst.beginTime = 1.06; burst.duration = 0.02; burst.lifetime = 1.3
        burst.velocity = 62; burst.velocityRange = 10; burst.emissionRange = .pi * 2; burst.yAcceleration = -26
        burst.scale = 0.05; burst.scaleSpeed = -0.02; burst.alphaSpeed = -0.75
        up.emitterCells = [burst]
        e.emitterCells = [up]
        back.addSublayer(e)
    }

    /// Everyone who moved in: one for each day you finished. They stroll around the blocks.
    private var neighbours: [(layer: CALayer, since: Date?)] = []
    private func makeNeighbours() {
        let since = things.indices.filter { $0 > 0 && things[$0].session == nil }.map { i in things[..<i].last { $0.session != nil }?.session?.at }
        let blocks = things.count / 4 + 1, tones = Pip.Tone.allCases.dropFirst()
        for (n, date) in since.suffix(10).enumerated() {
            let tone = tones[tones.startIndex + n % tones.count], side = 0.74 * Self.unit
            guard let face = Icon.fit(80, "neighbour " + tone.rawValue, { Pip.picture(.happy, tone.mark) }).cgImage(forProposedRect: nil, context: nil, hints: nil) else { continue }
            let (i, j) = Self.block((n * 5) % blocks), x = CGFloat(i) * Self.block, y = CGFloat(j) * Self.block, d: CGFloat = 2.14
            let corners = [(-d, -d), (d, -d), (d, d), (-d, d), (-d, -d)].map { CGPoint(x: x + $0.0, y: y + $0.1) }
            let l = CALayer(), who = CALayer()
            l.bounds = CGRect(x: 0, y: 0, width: side, height: side)
            l.anchorPoint = CGPoint(x: 0.5, y: 0.06)
            let part = CGFloat((n * 37) % 100) / 100, at = CGPoint(x: corners[0].x + (corners[1].x - corners[0].x) * part, y: corners[0].y)
            l.position = Self.flat(at.x, at.y)
            l.zPosition = Self.depth(at.x, at.y) + 0.3
            who.contents = face
            who.minificationFilter = .trilinear
            who.frame = l.bounds
            l.addSublayer(who)
            world.addSublayer(l)
            let lap = 62.0 + Double(n % 4) * 7, ahead = Double(n) * 17
            move(l, "position", corners.map { NSValue(point: Self.flat($0.x, $0.y)) }, lap, ahead: ahead, straight: true)
            move(l, "zPosition", corners.map { Self.depth($0.x, $0.y) + 0.3 }, lap, ahead: ahead, straight: true)
            move(who, "position.y", [side / 2, side / 2 + 3.5, side / 2], 0.62, ahead: Double(n) * 0.2)
            neighbours.append((l, date))
        }
    }

    /// What falls or drifts through the air today.
    private func makeAir() {
        if weather.snow { return makeSnow() }
        if weather.rain { return makeRain() }
        guard weather.air != .none else { return }
        let e = CAEmitterLayer(), c = CAEmitterCell(), glow = weather.air == .fireflies
        e.frame = bounds
        e.emitterShape = glow ? .rectangle : .line
        e.emitterPosition = CGPoint(x: bounds.width * (glow ? 0.5 : 0.35), y: glow ? bounds.height * 0.42 : bounds.maxY + 8)
        e.emitterSize = CGSize(width: bounds.width * (glow ? 0.8 : 1.3), height: glow ? bounds.height * 0.3 : 1)
        c.contents = glow ? Self.soft(NSColor(srgbRed: 1, green: 0.93, blue: 0.5, alpha: 1), [1, 0.5, 0])
            : Self.leaf(weather.air == .petals ? NSColor(srgbRed: 1, green: 0.72, blue: 0.80, alpha: 1) : NSColor(srgbRed: 0.95, green: 0.58, blue: 0.26, alpha: 1))
        c.birthRate = glow ? 3 : 1.6; c.lifetime = glow ? 4 : 20
        c.velocity = glow ? 7 : 24; c.velocityRange = 8
        c.emissionLongitude = glow ? 0 : -.pi / 2 + 0.45; c.emissionRange = glow ? .pi * 2 : 0.4
        c.spin = glow ? 0 : 0.8; c.spinRange = glow ? 0 : 1.6
        c.scale = glow ? 0.09 : 0.28; c.scaleRange = glow ? 0.03 : 0.1
        if glow { c.alphaSpeed = -0.22 }
        e.emitterCells = [c]
        e.beginTime = CACurrentMediaTime() - Double(c.lifetime)
        layer!.addSublayer(e)
    }
    private static func leaf(_ color: NSColor) -> CGImage {
        let c = CGContext(data: nil, width: 32, height: 32, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.setFillColor(color.cgColor)
        c.move(to: CGPoint(x: 3, y: 16)); c.addQuadCurve(to: CGPoint(x: 29, y: 16), control: CGPoint(x: 15, y: 32)); c.addQuadCurve(to: CGPoint(x: 3, y: 16), control: CGPoint(x: 15, y: 2)); c.fillPath()
        return c.makeImage()!
    }
    private func makeRain() {
        let e = CAEmitterLayer(), c = CAEmitterCell(), i = CGContext(data: nil, width: 3, height: 26, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        i.setFillColor(NSColor.white.cgColor); i.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: 3, height: 26), cornerWidth: 1.5, cornerHeight: 1.5, transform: nil)); i.fillPath()
        e.frame = bounds
        e.emitterShape = .line
        e.emitterPosition = CGPoint(x: bounds.midX, y: bounds.maxY + 10)
        e.emitterSize = CGSize(width: bounds.width * 1.1, height: 1)
        c.contents = i.makeImage()
        c.birthRate = 46; c.lifetime = 1.5; c.velocity = 380; c.velocityRange = 60; c.emissionLongitude = -.pi / 2
        c.scale = 0.4; c.scaleRange = 0.12; c.alphaRange = 0.2; c.color = NSColor.white.withAlphaComponent(0.42).cgColor
        e.emitterCells = [c]
        e.beginTime = CACurrentMediaTime() - 1.5
        layer!.addSublayer(e)
    }

    private func makeSnow() {
        let e = CAEmitterLayer(), c = CAEmitterCell()
        e.frame = bounds
        e.emitterShape = .line
        e.emitterPosition = CGPoint(x: bounds.midX, y: bounds.maxY + 6)
        e.emitterSize = CGSize(width: bounds.width * 1.2, height: 1)
        c.contents = Self.soft(.white, [1, 0.9, 0])
        c.birthRate = 7; c.lifetime = 16
        c.velocity = 26; c.velocityRange = 10
        c.emissionLongitude = -.pi / 2; c.emissionRange = 0.5
        c.scale = 0.055; c.scaleRange = 0.03
        c.alphaRange = 0.4
        e.emitterCells = [c]
        e.beginTime = CACurrentMediaTime() - 16 // already snowing when you arrive
        layer!.addSublayer(e)
    }

    /// New buildings fall into place, seen from close by, and then the whole island comes into view.
    private func arrive(_ n: Int) {
        let new = buildings.suffix(n), start = CACurrentMediaTime() + 0.35
        for (i, b) in new.enumerated() {
            let p = b.layer.position, t = start + Double(i) * 0.18
            let fall = CAKeyframeAnimation(keyPath: "position.y")
            fall.values = [p.y + 150, p.y, p.y + 7, p.y]
            fall.keyTimes = [0, 0.55, 0.78, 1]
            fall.timingFunctions = [.init(name: .easeIn), .init(name: .easeOut), .init(name: .easeIn)]
            let show = CABasicAnimation(keyPath: "opacity")
            show.fromValue = 0; show.toValue = 1
            for a in [fall, show] { a.duration = a === fall ? 0.55 : 0.12; a.beginTime = t; a.fillMode = .backwards; b.layer.add(a, forKey: a === fall ? "fall" : "show") }
        }
        guard let last = new.last else { return }
        let close = place(scale * 1.9, Self.flat(last.spot.x, last.spot.y, 0.7))
        let a = CABasicAnimation(keyPath: "transform")
        a.fromValue = CATransform3DMakeAffineTransform(close)
        a.toValue = world.transform
        a.duration = 1.1
        a.beginTime = start + 0.65 + Double(n - 1) * 0.18
        a.fillMode = .backwards
        a.timingFunction = .init(controlPoints: 0.5, 0, 0.1, 1)
        world.add(a, forKey: "camera")
    }

    // MARK: Looking around

    /// How high up the middle of the island sits.
    private static let level: CGFloat = 0.43
    private var scale: CGFloat = 1, look = CGPoint.zero, whole: CGFloat = 1, middle = CGPoint.zero
    private func fit() {
        let r = land.insetBy(dx: -1.3, dy: -1.3)
        let wide = (0.866 * r.width + 0.5 * r.height + 0.5) * Self.unit, tall = (0.227 * r.width + 0.393 * r.height + 2.6) * Self.unit
        whole = min(bounds.width / wide, (bounds.height - 50) / tall, 1.05)
        middle = Self.flat(land.midX, land.midY, 0.5)
        scale = whole; look = middle
        world.setAffineTransform(place(scale, look))
    }
    /// The world, with this spot of it in the middle of the picture.
    private func place(_ k: CGFloat, _ at: CGPoint) -> CGAffineTransform {
        CGAffineTransform(translationX: bounds.midX, y: bounds.height * Self.level).scaledBy(x: k, y: k).translatedBy(x: -at.x, y: -at.y)
    }
    private func go(_ k: CGFloat, _ at: CGPoint, over seconds: Double = 0) {
        scale = max(whole, min(whole * 5, max(k, whole), 2.6))
        // Seen whole it stays in the middle. The closer you are, the further you can go.
        let r = CGRect(x: 0, y: 0, width: (0.866 * land.width + 0.5 * land.height) * Self.unit, height: (0.227 * land.width + 0.393 * land.height) * Self.unit)
        let free = min(1, max(0, (scale / whole - 1) * 1.4))
        look = CGPoint(x: middle.x + max(-1, min(1, (at.x - middle.x) / (r.width / 2 * free + 0.001))) * r.width / 2 * free,
                       y: middle.y + max(-1, min(1, (at.y - middle.y) / (r.height / 2 * free + 0.001))) * r.height / 2 * free)
        hide()
        CATransaction.begin()
        if seconds > 0, Self.moves {
            CATransaction.setAnimationDuration(seconds)
            CATransaction.setAnimationTimingFunction(.init(controlPoints: 0.3, 0, 0.1, 1))
        } else { CATransaction.setDisableActions(true) }
        world.removeAnimation(forKey: "camera")
        world.setAffineTransform(place(scale, look))
        CATransaction.commit()
    }
    private func inWorld(_ p: NSPoint) -> CGPoint { p.applying(place(scale, look).inverted()) }
    /// Closer or further, with what is under the pointer staying there.
    private func zoom(_ by: CGFloat, at p: NSPoint, over seconds: Double = 0) {
        let under = inWorld(p), k = max(whole, min(2.6, scale * by))
        go(k, CGPoint(x: under.x - (p.x - bounds.midX) / k, y: under.y - (p.y - bounds.height * Self.level) / k), over: seconds)
    }
    var zoomed: Bool { scale > whole * 1.02 }

    override func magnify(with event: NSEvent) { zoom(1 + event.magnification, at: convert(event.locationInWindow, from: nil)) }
    override func scrollWheel(with event: NSEvent) {
        if event.hasPreciseScrollingDeltas { go(scale, CGPoint(x: look.x - event.scrollingDeltaX / scale, y: look.y + event.scrollingDeltaY / scale)) }
        else { zoom(1 + event.scrollingDeltaY * 0.06, at: convert(event.locationInWindow, from: nil)) }
    }
    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    private var dragged: CGFloat = 0, nest = CGPoint.zero, standing: CGFloat = 0
    /// Pip in your hand: where Pip stood, and how far in front of everything.
    private var home: (at: CGPoint, z: CGFloat)?
    private func carry(_ event: NSEvent) {
        guard let pip, home != nil else { return }
        let w = inWorld(convert(event.locationInWindow, from: nil)), was = pip.position
        if pip.zPosition != 900 { onTap?(.up) }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        pip.removeAnimation(forKey: "position.y"); pip.removeAnimation(forKey: "back")
        pip.zPosition = 900
        pip.position = CGPoint(x: w.x, y: w.y - pip.bounds.height * 0.4)
        pip.transform = CATransform3DMakeRotation(max(-0.35, min(0.35, (was.x - pip.position.x) * 0.03)), 0, 0, 1)
        CATransaction.commit()
    }
    private func putDown() {
        guard let pip, let home else { return }
        self.home = nil
        guard pip.zPosition == 900 else { return }
        let from = pip.position, tilt = pip.transform
        onTap?(.release)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        CATransaction.setCompletionBlock { [weak self] in
            guard let self, self.home == nil else { return }
            CATransaction.begin(); CATransaction.setDisableActions(true); pip.zPosition = home.z; CATransaction.commit()
            idle()
        }
        pip.position = home.at; pip.transform = CATransform3DIdentity
        if Self.moves {
            for (key, a, b) in [("position", NSValue(point: from), NSValue(point: home.at)), ("transform", NSValue(caTransform3D: tilt), NSValue(caTransform3D: CATransform3DIdentity))] {
                let s = CASpringAnimation(keyPath: key)
                s.fromValue = a; s.toValue = b; s.stiffness = 150; s.damping = 13; s.mass = 1
                s.duration = min(s.settlingDuration, 1.1)
                pip.add(s, forKey: key == "position" ? "back" : "tilt")
            }
        }
        CATransaction.commit()
    }
    override func mouseDown(with event: NSEvent) {
        dragged = 0
        home = nil
        if let pip, pip.frame.insetBy(dx: 4, dy: 2).contains(inWorld(convert(event.locationInWindow, from: nil))) { home = (nest, standing); return }
        if event.clickCount == 2 { let p = convert(event.locationInWindow, from: nil); if zoomed { go(whole, middle, over: 0.4) } else { zoom(2.2, at: p, over: 0.4) } }
    }
    override func mouseDragged(with event: NSEvent) {
        dragged += abs(event.deltaX) + abs(event.deltaY)
        if home != nil { if dragged > 3 { hide(); carry(event) }; return }
        if dragged > 3 { go(scale, CGPoint(x: look.x - event.deltaX / scale, y: look.y + event.deltaY / scale)) }
    }
    override func mouseUp(with event: NSEvent) {
        if home != nil, dragged > 3 { return putDown() }
        home = nil
        guard dragged <= 3, event.clickCount == 1 else { return }
        let p = convert(event.locationInWindow, from: nil), w = inWorld(p)
        if let pip, pip.frame.insetBy(dx: 6, dy: 4).contains(w) { bounce(pip, 0.25); onTap?(.pip); return }
        if let ship, ship.frame.insetBy(dx: ship.frame.width * 0.32, dy: ship.frame.height * 0.2).contains(w) { onTap?(.whoosh); launch(ship); return }
        if let sleigh, let f = (sleigh.presentation() ?? sleigh).frame as CGRect?, f.insetBy(dx: f.width * 0.1, dy: f.height * 0.25).contains(w) { bounce(sleigh, 0.05); onTap?(.jingle); return }
        if let tree, tree.frame.insetBy(dx: tree.frame.width * 0.3, dy: tree.frame.height * 0.14).contains(w) { bounce(tree, 0.05); onTap?(weather.festive ? .jingle : .tap); return }
        if let n = neighbours.first(where: { ($0.layer.presentation() ?? $0.layer).frame.insetBy(dx: -4, dy: -2).contains(w) }) {
            bounce(n.layer.sublayers![0], 0.25); onTap?(.pip); greet(n.layer, n.since); return
        }
        if let i = building(at: w) { tick(); bounce(buildings[i].layer, 0.06); show(i); onTap?(.tap) }
    }

    private func building(at w: CGPoint) -> Int? {
        buildings.indices.filter { i in
            let b = buildings[i], foot = Self.flat(b.spot.x, b.spot.y), top = b.layer.bounds.height * (b.high - b.layer.anchorPoint.y)
            return CGRect(x: foot.x - 34, y: foot.y - 18, width: 68, height: top + 18).contains(w)
        }.max { buildings[$0].layer.zPosition < buildings[$1].layer.zPosition }
    }
    override func mouseMoved(with event: NSEvent) {
        guard dragged <= 3 || NSEvent.pressedMouseButtons == 0 else { return }
        if let i = building(at: inWorld(convert(event.locationInWindow, from: nil))) { show(i) } else { hide() }
    }
    override func mouseExited(with event: NSEvent) { hide() }
    /// What it was for, how long it took and when.
    func show(_ i: Int) {
        guard shown != i else { return }
        guard let s = buildings[i].thing.session else { hide(); return }
        shown = i
        let (title, line) = words?(s) ?? (s.label, "")
        bubble.say(title, line)
        let b = buildings[i], top = CGPoint(x: b.layer.position.x, y: Self.flat(b.spot.x, b.spot.y).y + b.layer.bounds.height * (b.high - b.layer.anchorPoint.y)).applying(place(scale, look))
        let size = bubble.frame.size
        bubble.setFrameOrigin(NSPoint(x: max(8, min(bounds.width - size.width - 8, top.x - size.width / 2)).rounded(), y: max(8, min(bounds.height - size.height - 8, top.y + 6)).rounded()))
        bubble.isHidden = false
    }
    /// Who this is, for a moment.
    private func greet(_ l: CALayer, _ since: Date?) {
        shown = nil
        bubble.say("Neighbor", "Moved in " + (since?.formatted(.dateTime.month().day()) ?? "today") + ", when you finished the day")
        let p = (l.presentation() ?? l).position.applying(place(scale, look)), size = bubble.frame.size
        bubble.setFrameOrigin(NSPoint(x: max(8, min(bounds.width - size.width - 8, p.x - size.width / 2)).rounded(), y: min(bounds.height - size.height - 8, p.y + 34 * scale).rounded()))
        bubble.isHidden = false
    }
    private func hide() { shown = nil; bubble.isHidden = true }

    private func bounce(_ l: CALayer, _ much: CGFloat) {
        guard Self.moves else { return }
        let a = CAKeyframeAnimation(keyPath: "transform")
        a.values = [(1, 1), (1 + much, 1 - much), (1 - much * 0.6, 1 + much), (1 + much * 0.3, 1 - much * 0.3), (1, 1)].map { CATransform3DMakeScale($0.0, $0.1, 1) }
        a.timingFunctions = (0..<4).map { _ in .init(name: .easeInEaseOut) }
        a.duration = 0.42
        l.add(a, forKey: "bounce")
    }
    /// Up it goes, and a moment later it is back on its pad.
    private func launch(_ l: CALayer) {
        guard Self.moves, l.animation(forKey: "launch") == nil else { return }
        tick()
        let y = l.position.y, a = CAKeyframeAnimation(keyPath: "position.y")
        a.values = [y, y - 1, y + 700, y + 700, y + 700, y]
        a.keyTimes = [0, 0.08, 0.5, 0.501, 0.75, 1]
        a.timingFunctions = [.init(name: .easeInEaseOut), .init(controlPoints: 0.6, 0, 0.9, 0.6), .init(name: .linear), .init(name: .linear), .init(controlPoints: 0.1, 0.5, 0.3, 1)]
        a.duration = 4.2
        let fire = CAEmitterLayer(), c = CAEmitterCell()
        fire.emitterPosition = CGPoint(x: l.bounds.midX, y: l.bounds.height * l.anchorPoint.y + 6)
        fire.emitterSize = CGSize(width: 8, height: 1)
        c.contents = Self.soft(NSColor(srgbRed: 1, green: 0.72, blue: 0.4, alpha: 1), [1, 0.6, 0])
        c.birthRate = 45; c.lifetime = 0.5; c.velocity = 70; c.emissionLongitude = -.pi / 2; c.emissionRange = 0.35; c.scale = 0.2; c.scaleSpeed = -0.25; c.alphaSpeed = -1.6
        fire.emitterCells = [c]
        fire.beginTime = CACurrentMediaTime()
        fire.zPosition = -1
        l.addSublayer(fire)
        l.zPosition += 800
        CATransaction.begin()
        CATransaction.setCompletionBlock { fire.removeFromSuperlayer(); l.zPosition -= 800 }
        l.add(a, forKey: "launch")
        CATransaction.commit()
    }

    /// The same dice every time, so trees and stars stay where they were.
    private struct Dice {
        var s: UInt64
        init(_ seed: UInt64) { s = seed &* 0x9E3779B97F4A7C15 }
        mutating func roll(_ a: Double, _ b: Double) -> Double {
            s ^= s << 13; s ^= s >> 7; s ^= s << 17
            return a + (b - a) * Double(s % 100_000) / 100_000
        }
    }

    private final class Bubble: NSView {
        private let title = NSTextField(labelWithString: ""), line = NSTextField(labelWithString: "")
        init() {
            super.init(frame: .zero)
            wantsLayer = true
            isHidden = true
            title.font = roundedFont(13, .semibold); line.font = .systemFont(ofSize: 11)
            title.textColor = .black; line.textColor = NSColor(white: 0.4, alpha: 1)
            title.lineBreakMode = .byTruncatingTail
            layer!.backgroundColor = NSColor.white.cgColor
            layer!.cornerRadius = 12; layer!.cornerCurve = .continuous
            shadow = NSShadow()
            layer!.shadowOpacity = 0.2; layer!.shadowRadius = 8; layer!.shadowOffset = CGSize(width: 0, height: -2)
            addSubview(title); addSubview(line)
        }
        required init?(coder: NSCoder) { fatalError() }
        func say(_ a: String, _ b: String) {
            title.stringValue = a; line.stringValue = b
            title.sizeToFit(); line.sizeToFit()
            let w = min(240, max(title.frame.width, line.frame.width))
            line.frame = NSRect(x: 12, y: 8, width: w, height: line.frame.height)
            title.frame = NSRect(x: 12, y: line.frame.maxY + 1, width: w, height: title.frame.height)
            setFrameSize(NSSize(width: w + 24, height: title.frame.maxY + 8))
        }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}

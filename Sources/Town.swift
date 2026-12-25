import AppKit

/// The town as a small living island. Every session is a building, longer ones are bigger, and it is day, night or snowing when it is for you.
/// Pan with two fingers or by dragging, pinch to come closer, double-click to come close and go back.
/// Everything that moves is handed to the screen once, so the app itself does nothing while you watch.
final class TownScene: NSView, Drifts {
    typealias Thing = (icon: String, flag: Bool, session: Session?)
    let things: [Thing], weather: Weather, best: Int, visitors: Visitors
    let world = CALayer(), back = CALayer()
    private(set) var buildings: [(layer: CALayer, name: String, spot: CGPoint, scale: CGFloat, thing: Thing, high: CGFloat)] = []
    private var rising: CALayer?, risingName = ""
    var pip: CALayer?, blimp: CALayer?, ship: CALayer?, sleigh: CALayer?, tree: CALayer?
    /// The sun, the moon, or the Earth when you are on the moon. The two clouds, the whale, the big thing by the water, and the lamps.
    var sun: CALayer?, sky: [CALayer] = [], whale: CALayer?, landmark: (layer: CALayer, name: String)?, lamps: [(spot: CGPoint, layer: CALayer)] = [], woods: [CGPoint] = []
    /// What is not a building and still has something to say.
    var found: [Found] = []
    /// What to say about a building, and what happens on a click.
    var ink: NSColor { weather.ink }
    var words: ((Session) -> (String, String))?, onTap: ((Sfx) -> Void)?
    private let bubble = Bubble()
    private var shown: Int?
    /// Something was tapped and said its line. It stays until the pointer has gone this far.
    private var said: (at: NSPoint, far: CGFloat, link: URL?)?
    /// Opens the page a line comes from.
    var open: (URL) -> Void = { NSWorkspace.shared.open($0) }

    /// Points for one unit of the 3D world before zooming.
    static let unit: CGFloat = 40
    static let block: CGFloat = 5.4
    static func flat(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat = 0) -> CGPoint { // the camera of make-town.py
        CGPoint(x: (0.866 * x + 0.5 * y) * unit, y: (-0.227 * x + 0.393 * y + 0.891 * z) * unit)
    }
    static func depth(_ x: CGFloat, _ y: CGFloat) -> CGFloat { -y * 10 + x * 0.01 }
    static var moves: Bool { Stage.moves && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    // MARK: A box you look into

    /// The sky is far behind the island, so it goes the other way when you look from the side.
    func drift(_ p: CGPoint) {
        guard back.sublayers != nil else { return }
        back.shift(-p.x * Self.spare, -p.y * Self.spare * 0.6)
    }
    static let spare: CGFloat = 7
    /// The edge of the box, in front of everything: shaded under the top, lit along the bottom.
    private func makeFrame() {
        let r: CGFloat = 24, side = r * 2 + 24, l = CALayer()
        l.contents = Touch.picture(CGSize(width: side, height: side)) { b in
            NSGraphicsContext.saveGraphicsState()
            Touch.fall(into: b, radius: r, NSColor(srgbRed: 0.04, green: 0.06, blue: 0.16, alpha: weather.dark ? 0.75 : 0.42), blur: 9, down: 3)
            NSGraphicsContext.restoreGraphicsState()
            Touch.rim(b, r, NSColor(white: 1, alpha: weather.dark ? 0.25 : 0.6), from: 0, to: 0.33)
        }
        l.contentsScale = 2
        let mid = (r + 11) / side
        l.contentsCenter = CGRect(x: mid, y: mid, width: 1 - mid * 2, height: 1 - mid * 2)
        l.frame = bounds
        l.zPosition = 1000
        layer!.addSublayer(l)
    }

    // MARK: Where things go

    /// Blocks wrap around the ones before, so nothing ever moves once it stands.
    static func block(_ k: Int) -> (Int, Int) {
        var n = 0
        while (n + 1) * (n + 1) <= k { n += 1 }
        let i = k - n * n
        return i < n ? (n, i) : (i - n, n)
    }
    static func plot(_ k: Int) -> CGPoint {
        let b = block(k / 4), p = [(-1, -1), (1, -1), (-1, 1), (1, 1)][k % 4]
        return CGPoint(x: CGFloat(b.0) * block + CGFloat(p.0) * 1.04, y: CGFloat(b.1) * block + CGFloat(p.1) * 1.04)
    }
    /// Short sessions put up something small, long ones something grand, and each kind takes turns with its three colors.
    static func piece(_ icon: String, seconds: Double, seed: Int) -> (name: String, scale: CGFloat) {
        let size = seconds < 1490 ? 0 : seconds < 2690 ? 1 : 2, color = ["", "-b", "-c"][abs(seed) % 3]
        switch icon {
        case "home": return (["cottage", "home", "villa"][size] + ["", "-b", "-h"][abs(seed) % 3], 1)
        case "bank": return (["branch", "bank", "hq"][size] + color, 1)
        case "school": return (["schoolhouse", "school", "campus"][size] + color, 1)
        default: return size == 2 ? (icon + "-l", 1) : (icon + color, [0.82, 1][size])
        }
    }
    /// How version 9 chose. What it built stays exactly like this.
    static func piece9(_ icon: String, seconds: Double, seed: Int) -> (name: String, scale: CGFloat) {
        var size = seconds < 1490 ? 0 : seconds < 2690 ? 1 : 2
        if abs(seed) % 5 == 4, size == 1 { size = 2 } // now and then a usual one comes out grander
        switch icon {
        case "home": return (["cottage", "home", "villa"][size] + ["", "-b", "-h"][abs(seed) % 3], 1)
        case "bank": return (["branch", "bank", "hq"][size], 1)
        case "school": return (["schoolhouse", "school", "campus"][size], 1)
        default: return (icon, [0.82, 1, 1.16][size])
        }
    }
    static func piece(_ t: Thing) -> (name: String, scale: CGFloat) {
        guard let s = t.session else { return (t.icon, 1) }
        guard let turn = s.turn else { return piece9(s.icon, seconds: s.seconds, seed: Int(s.at.timeIntervalSince1970)) }
        return piece(s.icon, seconds: s.seconds, seed: turn)
    }
    static func names(_ things: [Thing], _ w: Weather) -> Set<String> {
        Set(things.map { piece($0).name } + ["lamp", "site"] + (w.space ? [] : ["cloud"]) + (w.world.map { [$0.ground, $0.landmark] + $0.trees + $0.pieces } ?? ["ground", w.leaf, "pine"]) + (w.holiday?.pieces ?? []))
    }

    // MARK: Building it

    /// `rising` is what the running session is putting up. `fresh` is how many arrived since you last looked.
    /// `glad` is for a day that is done: a rainbow over the island, or northern lights at night.
    init(_ things: [Thing], best: Int, size: NSSize, weather: Weather = Weather(), sign: CGFloat = 0, pip face: NSImage?, rising: (icon: String, seconds: Double)?, fresh: Int = 0, glad: Bool = false, visitors: Visitors = .none) {
        var weather = weather
        weather.pink = visitors.small?.id == "pink"
        self.sign = sign
        self.things = things; self.weather = weather; self.best = best; self.visitors = visitors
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
        for (k, t) in things.enumerated() { addBuilding(k, t) }
        makeNext(face, rising)
        makeLife()
        makeNeighbours()
        if weather.newYear, weather.light != .day { fireworks() }
        if weather.festive { makeChristmas() } else { makeWorld(); if let h = weather.holiday { dressUp(h) } }
        makeGuests()
        makeSmall()
        world.sublayers?.sort { $0.zPosition < $1.zPosition } // back to front
        makeAir()
        makeFrame()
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

    /// How much of the top of the sky has words on it, on the left. No stars there: next to words they look like full stops.
    private var sign: CGFloat = 0
    func clear(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        let p = CGPoint(x: x * bounds.width, y: y * bounds.height)
        return p.x < bounds.width * 0.76 && p.y > bounds.height - sign - 4 ? CGPoint(x: p.x, y: p.y - sign - 4) : p
    }

    func stand(_ name: String, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat = 0, scale: CGFloat = 1) -> CALayer {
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
        g.frame = back.bounds.insetBy(dx: -Self.spare - 1, dy: -Self.spare - 1)
        g.colors = weather.colors.map(\.cgColor)
        g.locations = [0, 0.6, 0.76, 1]
        g.startPoint = CGPoint(x: 0.5, y: 0); g.endPoint = CGPoint(x: 0.5, y: 1)
        back.addSublayer(g)
        var dice = Dice(7)
        if weather.world == .lights, night { aurora(glad) } else if glad { reward() }
        if weather.bow, !night, !glad { rainbow() }
        if weather.space { stars(&dice) }
        if night && !weather.rain || weather.space {
            for part in 0..<2 {
                let s = CAShapeLayer(), p = CGMutablePath()
                for _ in 0..<16 {
                    let r = CGFloat(dice.roll(0.5, 1.2))
                    p.addEllipse(in: CGRect(origin: clear(CGFloat(dice.roll(0, 1)), CGFloat(dice.roll(0.78, 1))), size: CGSize(width: r * 2, height: r * 2)))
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
        if weather.space { earth(CGPoint(x: size.width - 57, y: size.height - 52)); return }
        let sun = CALayer(), r: CGFloat = 17
        self.sun = sun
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
            sky.append(c)
            move(c, "position.x", [-w, size.width + w], i == 0 ? 95 : 140, ahead: i == 0 ? 55 : 45)
        }
        if weather.world?.sea == false { cloudBank(); return }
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
    static func moon(_ phase: Double, _ r: CGFloat) -> CALayer {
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
        if weather.dark || weather.space { aurora(true) } else { rainbow(); if weather.bow { rainbow(1) } }
    }
    /// Northern lights. In their own world they are there every night, and brighter once the day is done.
    private func aurora(_ glad: Bool) {
        let size = bounds.size
        for i in 0..<(glad ? 3 : 2) {
            let l = CALayer(), most: Float = glad ? weather.world == .lights ? 1 : 0.8 : 0.72
            l.contents = Self.curtain(i)
            l.frame = CGRect(x: -30, y: size.height * (0.52 + 0.05 * CGFloat(i)), width: size.width + 60, height: size.height * 0.48)
            l.opacity = most
            back.addSublayer(l)
            move(l, "opacity", [most, most * 0.44, most], 7 + Double(i) * 2, ahead: Double(i) * 3)
            move(l, "position.x", [l.position.x - 18, l.position.x + 18, l.position.x - 18], 16 + Double(i) * 5)
        }
    }
    /// The second one is further out, fainter and the other way round.
    func rainbow(_ n: Int = 0) {
        let size = bounds.size, mid = CGPoint(x: size.width * 0.46, y: size.height * 0.40), bow = CALayer(), fade = CAGradientLayer()
        bow.frame = back.bounds; fade.frame = back.bounds
        fade.colors = [NSColor.clear.cgColor, NSColor.black.cgColor]
        fade.startPoint = CGPoint(x: 0.5, y: 0.42); fade.endPoint = CGPoint(x: 0.5, y: 0.62)
        bow.mask = fade
        back.addSublayer(bow)
        let colors = [(1.0, 0.45, 0.48), (1.0, 0.70, 0.42), (1.0, 0.90, 0.52), (0.52, 0.86, 0.60), (0.45, 0.72, 0.98), (0.70, 0.58, 0.95)]
        for (i, c) in (n == 0 ? colors : colors.reversed()).enumerated() {
            let l = CAShapeLayer(), p = CGMutablePath()
            p.addArc(center: mid, radius: size.width * (n == 0 ? 0.43 : 0.55) - CGFloat(i) * 6, startAngle: 0, endAngle: .pi, clockwise: false)
            l.path = p; l.fillColor = nil; l.lineWidth = 6.4
            l.strokeColor = NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: 1).cgColor
            l.opacity = n == 0 ? 0.5 : 0.28
            bow.addSublayer(l)
        }
    }

    /// One curtain of northern lights: bright along a waving foot, fading upward in faint folds.
    static func curtain(_ n: Int) -> CGImage {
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
    private(set) var land = CGRect.zero
    /// How much lower everything flat lies in a town that goes far back, or its last rows would be under the grass.
    var under: CGFloat { min(0, Self.depth(0, land.maxY + 12) + 240) }
    private func makeLand() {
        let count = things.count / 4 + 1, used = (0..<count).map(Self.block)
        let m = used.map(\.0).max()!, n = used.map(\.1).max()!, b = Self.block
        land = CGRect(x: -b / 2, y: -b / 2, width: CGFloat(m + 1) * b, height: CGFloat(n + 1) * b)
        fit() // whoever stays has a place in the picture, and land of their own there
        lay(land, round: 1)
        for g in greens { lay(g, round: 0.72) } // a bit more land for whoever stays

        var dice = Dice(11)
        // Only what there is a picture of.
        let kinds = (weather.world?.trees ?? []).filter { TownArt.image($0, weather) != nil }, ground = groundName
        func tree(_ x: CGFloat, _ y: CGFloat) {
            let s = CGFloat(dice.roll(0.8, 1.15))
            shadow(x, y, 0.42 * s, z: -0.1)
            let k = dice.roll(0, 1)
            world.addSublayer(stand(kinds.isEmpty ? k < 0.45 ? "pine" : weather.leaf : kinds[min(kinds.count - 1, Int(k * Double(kinds.count)))], x, y, -0.1, scale: s))
            woods.append(CGPoint(x: x, y: y))
        }
        for k in 0..<count {
            let (i, j) = Self.block(k), x = CGFloat(i) * b, y = CGFloat(j) * b
            let g = stand(ground, x, y)
            g.zPosition = under - 600 + Self.depth(x, y) * 0.1 * min(1, 60 / land.maxY)
            world.addSublayer(g)
            for (dx, dy) in [(-2.2, -2.2), (2.2, 2.2), (2.2, -2.2)] {
                let l = stand("lamp", x + dx, y + dy, -0.05, scale: 0.9)
                world.addSublayer(l)
                lamps.append((CGPoint(x: x + dx, y: y + dy), l))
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
            if dice.roll(0, 1) < 0.3 { let x = x + CGFloat(dice.roll(-0.25, 0.25)); if !taken(x) { tree(x, r.minY) } }
        }
        for y in stride(from: r.minY + 0.8, through: r.maxY - 0.8, by: 1.2) {
            if weather.holiday != nil || weather.world != nil, abs(y - land.midY) < 1.3 { continue } // room for the big tree and the snowman
            if dice.roll(0, 1) < 0.7, weather.world != .orchard || y > land.minY + 1.9 { tree(r.minX, y) } // the tractor is there
            if dice.roll(0, 1) < 0.35, !cleared(y) { tree(r.maxX, y) }
        }
    }

    static func soft(_ color: NSColor, _ stops: [CGFloat]) -> CGImage {
        let c = CGContext(data: nil, width: 96, height: 96, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let g = CGGradient(colorsSpace: nil, colors: stops.map { color.withAlphaComponent($0).cgColor } as CFArray, locations: nil)!
        c.drawRadialGradient(g, startCenter: CGPoint(x: 48, y: 48), startRadius: 0, endCenter: CGPoint(x: 48, y: 48), endRadius: 48, options: [])
        return c.makeImage()!
    }
    static let dim = soft(NSColor(srgbRed: 0.10, green: 0.14, blue: 0.30, alpha: 1), [0.42, 0.34, 0]), warmth = soft(NSColor(srgbRed: 1, green: 0.80, blue: 0.45, alpha: 1), [0.75, 0.28, 0]), rosy = soft(NSColor(srgbRed: 1, green: 0.50, blue: 0.74, alpha: 1), [0.8, 0.32, 0])
    @discardableResult
    func shadow(_ x: CGFloat, _ y: CGFloat, _ half: CGFloat, z: CGFloat = 0) -> CALayer {
        let l = CALayer(), u = Self.unit
        l.contents = Self.dim
        l.bounds = CGRect(x: 0, y: 0, width: half * 2, height: half * 2)
        l.setAffineTransform(CGAffineTransform(a: 0.866 * u, b: -0.227 * u, c: 0.5 * u, d: 0.393 * u, tx: 0, ty: 0))
        l.position = Self.flat(x + 0.06, y - 0.06, z)
        l.zPosition = under - 300
        l.opacity = weather.dark ? 0.8 : 0.55
        world.addSublayer(l)
        return l
    }
    func glow(_ x: CGFloat, _ y: CGFloat) {
        for (z, w, h, a) in [(0.0, 2.6, 1.3, 0.55), (0.72, 0.9, 0.9, 0.8)] {
            let l = CALayer()
            l.contents = weather.pink ? Self.rosy : Self.warmth
            l.bounds = CGRect(x: 0, y: 0, width: CGFloat(w) * Self.unit, height: CGFloat(h) * Self.unit)
            l.position = Self.flat(x, y, CGFloat(z))
            l.zPosition = z == 0 ? under - 250 : Self.depth(x, y) + 0.1
            l.opacity = Float(a)
            world.addSublayer(l)
        }
    }

    private func addBuilding(_ k: Int, _ t: Thing) {
        let at = Self.plot(k), (name, scale) = Self.piece(t)
        shadow(at.x, at.y, (name.hasPrefix("balloon") ? 0.6 : 1.25) * scale)
        let l = stand(name, at.x, at.y, scale: scale)
        if t.flag {
            let f = CALayer(), side = 3.1 * Self.unit
            f.contents = TownArt.image("flag", weather)
            f.minificationFilter = .trilinear
            f.frame = CGRect(x: l.bounds.width / 2 - side / 2, y: l.bounds.height * l.anchorPoint.y - side * (0.5 - 0.82 * 0.891 / 3.1), width: side, height: side)
            l.addSublayer(f)
        }
        world.addSublayer(l)
        if name.hasPrefix("balloon") { move(l, "position.y", [l.position.y + 6, l.position.y + 26, l.position.y + 6], 9) }
        buildings.append((l, name, at, scale, t, TownArt.extent(name, weather).maxY))
    }

    /// The plot for the next one: Pip waits there, and while you work it goes up floor by floor.
    private func makeNext(_ face: NSImage?, _ next: (icon: String, seconds: Double)?) {
        let at = Self.plot(things.count)
        var stands = at
        if let next {
            let (name, scale) = Self.piece(next.icon, seconds: next.seconds, seed: things.filter { $0.session?.icon == next.icon }.count)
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
    func move(_ l: CALayer, _ key: String, _ values: [Any], _ seconds: Double, ahead: Double = 0, times: [NSNumber]? = nil, straight: Bool = false, jumps: Bool = false) {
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

    func has(_ id: String) -> Bool { best >= Extra.all.first { $0.id == id }!.at }
    /// What came by itself as the town grew. Every world has its own way of showing it.
    private func makeLife() {
        let mid = CGPoint(x: land.midX, y: land.midY), world = weather.world, sea = world?.sea != false
        if has("car") || visitors.small?.id == "taxis" {
            for k in 0..<max(1, min(8, (things.count + 3) / 4)) { // one keeps circling each block, on the right side of the road
                let (i, j) = Self.block(k), x = CGFloat(i) * Self.block, y = CGFloat(j) * Self.block, d: CGFloat = 2.5
                let kind = visitors.small?.id == "taxis" ? "taxi" : world == .moon && TownArt.image("rover3", weather) != nil ? "rover" : k % 2 == 0 ? "taxi" : "car"
                let corners = [(-d, -d), (-d, d), (d, d), (d, -d), (-d, -d)].map { CGPoint(x: x + $0.0, y: y + $0.1) }
                let c = stand("\(kind)0", x, y - d, -0.1)
                if weather.dark { c.shadowColor = NSColor(srgbRed: 1, green: 0.85, blue: 0.5, alpha: 1).cgColor; c.shadowOpacity = 0.5; c.shadowRadius = 5; c.shadowOffset = .zero }
                self.world.addSublayer(c)
                let lap = 21.0 + Double(k % 3), ahead = Double(k) * 6.1
                move(c, "position", corners.map { NSValue(point: Self.flat($0.x, $0.y, -0.1)) }, lap, ahead: ahead, straight: true)
                move(c, "zPosition", corners.map { Self.depth($0.x, $0.y) }, lap, ahead: ahead, straight: true)
                move(c, "contents", [1, 0, 3, 2].compactMap { TownArt.image("\(kind)\($0)", weather) }, lap, ahead: ahead, times: [0, 0.25, 0.5, 0.75, 1], jumps: true)
                if let small = visitors.small, small.id == "taxis" { found.append(Found(layer: c, body: TownArt.extent("\(kind)0", weather), line: small.line)) }
            }
        }
        if has("boat") { sail(weather.world?.boat ?? "boat") }
        if has("isle") {
            let x = mid.x + land.width * 0.13, y = land.maxY + 3.9, dish = world == .moon && TownArt.image("dish", weather) != nil
            let l = stand(dish ? "dish" : "isle", x, y, sea ? -0.2 : -0.5, scale: 0.95)
            if world == .clouds { nestle(l, 1.1); hover(l, 5, 11) }
            self.world.addSublayer(l)
            if weather.dark, !dish { // its beam sweeps by
                let g = CALayer(), at = Self.flat(x, y, 1.15)
                g.contents = Self.warmth
                g.bounds = CGRect(x: 0, y: 0, width: 5.5 * Self.unit, height: 1.1 * Self.unit)
                g.position = at
                g.zPosition = Self.depth(x, y) + 0.1
                self.world.addSublayer(g)
                move(g, "opacity", [0.15, 0.85, 0.15], 4)
                move(g, "transform.scale.x", [0.25, 1, 0.25], 4)
            }
        }
        if has("whale") || visitors.small?.id == "whalehat" { sea ? swim() : fly() }
        if has("blimp") {
            let y = land.maxY + 0.6, from = land.minX - 9, to = land.maxX + 9, b: CALayer
            if weather.space { // nothing to float in, so a rocket goes by instead
                b = stand("ship", mid.x, y, 2.9)
                b.anchorPoint = CGPoint(x: 0.5, y: 0.5)
                b.transform = CATransform3DMakeRotation(-1.35, 0, 0, 1)
            } else { b = stand("blimp", mid.x, y, 2.9) }
            b.zPosition = 700
            self.world.addSublayer(b)
            move(b, "position", [NSValue(point: Self.flat(from, y, 2.9)), NSValue(point: Self.flat(to, y, 2.9))], Double(to - from) * 3.6, ahead: 30)
            blimp = b
        }
        if has("rocket") {
            let aside = weather.world == .puddles // the duck is there
            let x = aside ? land.minX - 0.3 : land.minX - 3.1, y = aside ? land.maxY + 3.5 : mid.y + 1.6, pad = stand(weather.space ? "rocket-b" : "rocket", x, y, -0.2) // no beach on the moon
            if world == .clouds { nestle(pad, 1.1) }
            self.world.addSublayer(pad)
            let s = stand("ship", x, y, -0.2)
            self.world.addSublayer(s)
            ship = s
        }
    }

    /// The big tree by the water, a snowman across from it, and Santa coming over every so often.
    private func makeChristmas() {
        let far = min(2.4, max(1, 0.9 / whole)), y = land.midY // bigger as the island gets bigger, to still be seen
        shadow(land.minX - 0.42, y, 0.8, z: -0.1)
        let t = stand("bigtree", land.minX - 0.42, y, -0.1, scale: min(1.35, far))
        world.addSublayer(t)
        tree = t; landmark = (t, "bigtree")
        if weather.dark {
            let g = CALayer()
            g.contents = Self.warmth
            g.bounds = CGRect(x: 0, y: 0, width: 4.4 * Self.unit, height: 3.4 * Self.unit)
            g.position = Self.flat(land.minX - 0.42, y, 1)
            g.zPosition = under - 249
            g.opacity = 0.5
            world.addSublayer(g)
            move(g, "opacity", [0.5, 0.3, 0.5], 3.4)
        }
        shadow(land.maxX + 0.36, y, 0.42, z: -0.1)
        world.addSublayer(stand("snowman", land.maxX + 0.36, y, -0.1, scale: 0.95))
        makeSleigh(far)
    }
    /// It comes over every so often.
    private func makeSleigh(_ far: CGFloat) {
        let y = land.midY
        var up: CGFloat = 3.3 + 0.35 * far + max(0, land.height - 5) * 0.35, from = land.minX - 7 * far, to = land.maxX + 7 * far
        let s = stand("sleigh", land.midX - 1.2, y, up, scale: far)
        s.zPosition = 750
        world.addSublayer(s)
        sleigh = s
        // In a low window, just under the top of the sky, or under the words there.
        let over = s.frame.insetBy(dx: 0, dy: s.frame.height * 0.24).applying(place(scale, look)).maxY - (bounds.height - max(6, sign))
        if over > 0 { up -= over / (Self.flat(0, 0, 1).y - Self.flat(0, 0).y) / place(scale, look).d; s.position = Self.flat(land.midX - 1.2, y, up) }
        let trip = [0.0, 0.25, 0.5, 0.75, 1].map { k in NSValue(point: Self.flat(from + (to - from) * k, y, up + (k == 0.25 ? 0.3 : k == 0.75 ? -0.2 : 0))) }
        move(s, "position", trip + [trip.last!], 38, ahead: 38 - CACurrentMediaTime().truncatingRemainder(dividingBy: 38) + 4, times: [0, 0.16, 0.32, 0.48, 0.64, 1], straight: true)
    }

    /// The other days of the year.
    private func dressUp(_ h: Holiday) {
        let far = min(1.9, max(1, 0.8 / whole)), y = land.midY
        func put(_ name: String, _ x: CGFloat, _ k: CGFloat, second: Bool = false) -> CALayer {
            let y = second && weather.world != nil ? corner : y
            shadow(x, y, 0.7 * k, z: -0.1)
            let l = stand(name, x, y, -0.1, scale: k)
            world.addSublayer(l)
            return l
        }
        // Where a world has its own big thing, the holiday stands across from it.
        let own = weather.world != nil, right = land.maxX + 0.36, left = own ? right : land.minX - 0.42
        switch h {
        case .halloween:
            tree = put("pumpkin", left, min(1.2, far))
            if weather.dark { let g = CALayer(); g.contents = Self.warmth; g.bounds = CGRect(x: 0, y: 0, width: 3.4 * Self.unit, height: 1.8 * Self.unit); g.position = Self.flat(left, y, 0.1); g.zPosition = under - 249; g.opacity = 0.6; world.addSublayer(g); move(g, "opacity", [0.6, 0.35, 0.6], 2.6) }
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
        case .easter: tree = put("eggs", left, min(1.2, far)); _ = put("eggs", right, 0.7, second: true)
        case .valentine:
            for i in 0..<5 {
                let x = land.minX + land.width * [0.1, 0.8, 0.45, 0.95, 0.25][i], z = CGFloat(i) * 0.5 + 1.6, b = stand("heart", x, y, z, scale: (0.55 + 0.1 * CGFloat(i % 3)) * far)
                if weather.dark { var noon = weather; noon.light = .day; b.contents = TownArt.image("heart", noon) } // red at night too
                b.zPosition = 730
                world.addSublayer(b)
                let a = Self.flat(x, y, 0.4), up = CGPoint(x: a.x + 26, y: a.y + bounds.height / whole * 0.8)
                move(b, "position", [NSValue(point: a), NSValue(point: up)], 26 + Double(i) * 3, ahead: Double(i) * 6)
                move(b, "opacity", [0, 1, 1, 0], 26 + Double(i) * 3, ahead: Double(i) * 6, times: [0, 0.08, 0.75, 1], straight: true)
            }
        case .lunar:
            tree = put("lantern", left, min(1.25, far)); _ = put("lantern", right, min(1.1, far), second: true)
            for i in 0..<6 {
                let x = land.minX + land.width * [0.1, 0.85, 0.4, 0.65, 0.25, 1][i], b = stand("skylantern", x, y, CGFloat(i) * 0.5 + 2, scale: 0.6 * far)
                b.zPosition = 730
                world.addSublayer(b)
                let a = Self.flat(x, y, 0.6), up = CGPoint(x: a.x + 34, y: a.y + bounds.height / whole * 0.85)
                move(b, "position", [NSValue(point: a), NSValue(point: up)], 32 + Double(i) * 3, ahead: Double(i) * 7)
                move(b, "opacity", [0, 1, 1, 0], 32 + Double(i) * 3, ahead: Double(i) * 7, times: [0, 0.08, 0.8, 1], straight: true)
            }
        case .christmas: // in a world that was picked, only its tree, the snowman and Santa
            tree = put("bigtree", left, min(1.2, far)); _ = put("snowman", right, 0.95, second: true); makeSleigh(min(2.4, max(1, 0.9 / whole)))
        case .birthday, .july: break
        }
        if h.fireworks, weather.light != .day || weather.space { fireworks() }
    }

    /// Far away over the water, one every few seconds.
    func fireworks() {
        guard Self.moves else { return }
        let e = CAEmitterLayer(), up = CAEmitterCell(), burst = CAEmitterCell()
        e.frame = back.bounds
        e.emitterPosition = CGPoint(x: bounds.midX, y: bounds.height * 0.55)
        e.emitterSize = CGSize(width: bounds.width * 0.7, height: 1)
        e.emitterShape = .rectangle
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

    static func leaf(_ color: NSColor) -> CGImage {
        let c = CGContext(data: nil, width: 32, height: 32, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.setFillColor(color.cgColor)
        c.move(to: CGPoint(x: 3, y: 16)); c.addQuadCurve(to: CGPoint(x: 29, y: 16), control: CGPoint(x: 15, y: 32)); c.addQuadCurve(to: CGPoint(x: 3, y: 16), control: CGPoint(x: 15, y: 2)); c.fillPath()
        return c.makeImage()!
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
    private(set) var scale: CGFloat = 1, look = CGPoint.zero, whole: CGFloat = 1, middle = CGPoint.zero
    private func fit() {
        let r = land.insetBy(dx: -1.3, dy: -1.3)
        let wide = (0.866 * r.width + 0.5 * r.height + 0.5) * Self.unit, tall = (0.227 * r.width + 0.393 * r.height + 2.6) * Self.unit
        whole = min(bounds.width / wide, (bounds.height - 50) / tall, 1.05)
        middle = Self.flat(land.midX, land.midY, 0.5)
        scale = whole; look = middle
        world.setAffineTransform(place(scale, look))
    }
    /// The world, with this spot of it in the middle of the picture.
    func place(_ k: CGFloat, _ at: CGPoint) -> CGAffineTransform {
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
        let under = inWorld(p), most = min(2.6, whole * 5), k = max(whole, min(most, scale * by))
        if k != scale, k == whole || k == most { Touch.feel(.lift) } // as close or as far as it goes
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
        if pip.zPosition != 900 { Touch.feel(.lift) }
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
        Touch.feel(.notch)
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
                s.fromValue = a; s.toValue = b; s.stiffness = 150; s.damping = key == "position" ? 13 : 4.5; s.mass = 1 // down quickly, then rocks to a stop
                s.duration = min(s.settlingDuration, 1.8)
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
        tap(convert(event.locationInWindow, from: nil))
    }
    /// What happens where you click.
    func tap(_ p: NSPoint) {
        let w = inWorld(p)
        if let link = said?.link, !bubble.isHidden, bubble.frame.contains(p) { onTap?(.tap); hide(); open(link); return }
        // Whatever is in front of the buildings, by itself on a roof, or up in the air.
        let under = building(at: w), thing = found(at: p)
        if let f = thing, !f.behind, f.line != nil, pip.map({ !$0.frame.insetBy(dx: 6, dy: 4).contains(w) || depth(of: f.layer) > $0.zPosition }) ?? true, under.map({ depth(of: f.layer) >= buildings[$0].layer.zPosition }) ?? true { return say(f, p) }
        if let pip, pip.frame.insetBy(dx: 6, dy: 4).contains(w) { rock(pip, w.x < pip.frame.midX ? 0.35 : -0.35); onTap?(.pip); return }
        if let ship, ship.frame.insetBy(dx: ship.frame.width * 0.32, dy: ship.frame.height * 0.2).contains(w) { onTap?(.land); launch(ship); return }
        if let sleigh, let f = (sleigh.presentation() ?? sleigh).frame as CGRect?, f.insetBy(dx: f.width * 0.1, dy: f.height * 0.25).contains(w) { bounce(sleigh, 0.05); onTap?(.jingle); return }
        if let tree, tree.frame.insetBy(dx: tree.frame.width * 0.3, dy: tree.frame.height * 0.14).contains(w) { bounce(tree, 0.05); onTap?(weather.festive ? .jingle : .tap); return }
        if let n = neighbours.first(where: { ($0.layer.presentation() ?? $0.layer).frame.insetBy(dx: -4, dy: -2).contains(w) }) {
            rock(n.layer.sublayers![0], w.x < n.layer.frame.midX ? 0.35 : -0.35); onTap?(.pip); greet(n.layer, n.since); return
        }
        if let i = under { tick(); bounce(buildings[i].layer, 0.06); show(i); onTap?(.tap); return }
        if let f = thing { return say(f, p) }
        hide()
    }
    /// The one in front, of all that can be tapped here. Small ones are easier to hit than they look.
    private func found(at p: NSPoint) -> Found? {
        found.filter { f in
            let r = frame(of: f)
            return r.insetBy(dx: min(0, (r.width - 28) / 2), dy: min(0, (r.height - 28) / 2)).contains(p) && (f.layer.presentation() ?? f.layer).opacity > 0.05
        }.max { ($0.behind ? 0 : 1, $0.line == nil ? 0 : 1, depth(of: $0.layer)) < ($1.behind ? 0 : 1, $1.line == nil ? 0 : 1, depth(of: $1.layer)) }
    }
    /// How far in front the thing is that this belongs to.
    private func depth(of l: CALayer) -> CGFloat { var l = l; while let up = l.superlayer, up !== world, up !== back { l = up }; return l.zPosition }
    /// Where something is in the picture right now, wherever it has moved to.
    func frame(of f: Found) -> CGRect {
        let b = f.layer.bounds, r = CGRect(x: b.minX + f.body.minX * b.width, y: b.minY + f.body.minY * b.height, width: f.body.width * b.width, height: f.body.height * b.height)
        var points = [CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.minX, y: r.maxY), CGPoint(x: r.maxX, y: r.maxY)], l = f.layer
        while l !== layer, let up = l.superlayer {
            let now = l.presentation() ?? l, foot = CGPoint(x: now.bounds.minX + now.anchorPoint.x * now.bounds.width, y: now.bounds.minY + now.anchorPoint.y * now.bounds.height), t = now.affineTransform()
            points = points.map { let q = CGPoint(x: $0.x - foot.x, y: $0.y - foot.y).applying(t); return CGPoint(x: q.x + now.position.x, y: q.y + now.position.y) }
            l = up
        }
        let xs = points.map(\.x), ys = points.map(\.y)
        return CGRect(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
    }
    private func say(_ f: Found, _ p: NSPoint) {
        hide()
        onTap?(f.round ? .pip : .tap)
        if let act = f.tap { act() } else if f.round { rock(f.layer, p.x < frame(of: f).midX ? 0.35 : -0.35) } else if !f.behind { bounce(f.layer, 0.06) }
        guard let line = f.line else { return }
        bubble.say(line, f.link?.host().map { $0.hasPrefix("www.") ? String($0.dropFirst(4)) : $0 } ?? "", link: f.link != nil)
        let r = frame(of: f).intersection(bounds), size = bubble.frame.size, top = r.isNull ? p : CGPoint(x: r.midX, y: r.maxY)
        // Above it, or below where there is no room above.
        let y = top.y + 6 + size.height < bounds.height - 6 ? top.y + 6 : max(8, min(bounds.height - size.height - 8, (r.isNull ? p.y : r.minY) - size.height - 6))
        bubble.setFrameOrigin(NSPoint(x: max(8, min(bounds.width - size.width - 8, top.x - size.width / 2)).rounded(), y: y.rounded()))
        bubble.isHidden = false
        said = (p, f.link == nil ? 40 : 120, f.link)
    }

    private func building(at w: CGPoint) -> Int? {
        buildings.indices.filter { i in
            let b = buildings[i], foot = Self.flat(b.spot.x, b.spot.y), top = b.layer.bounds.height * (b.high - b.layer.anchorPoint.y)
            return CGRect(x: foot.x - 34, y: foot.y - 18, width: 68, height: top + 18).contains(w)
        }.max { buildings[$0].layer.zPosition < buildings[$1].layer.zPosition }
    }
    override func mouseMoved(with event: NSEvent) {
        guard dragged <= 3 || NSEvent.pressedMouseButtons == 0 else { return }
        let p = convert(event.locationInWindow, from: nil)
        if let said {
            if said.link != nil, bubble.frame.contains(p) { NSCursor.pointingHand.set(); return }
            if said.link != nil { NSCursor.arrow.set() }
            if hypot(p.x - said.at.x, p.y - said.at.y) < said.far { return }
        }
        if let i = building(at: inWorld(p)) { show(i) } else { hide() }
    }
    override func mouseExited(with event: NSEvent) { hide() }
    /// What it was for, how long it took and when.
    func show(_ i: Int) {
        guard shown != i else { return }
        said = nil
        guard let s = buildings[i].thing.session else { hide(); return }
        lift(i)
        shown = i
        let (title, line) = words?(s) ?? (s.label, "")
        bubble.say(title, line)
        let b = buildings[i], top = CGPoint(x: b.layer.position.x, y: Self.flat(b.spot.x, b.spot.y).y + b.layer.bounds.height * (b.high - b.layer.anchorPoint.y)).applying(place(scale, look))
        let size = bubble.frame.size
        bubble.setFrameOrigin(NSPoint(x: max(8, min(bounds.width - size.width - 8, top.x - size.width / 2)).rounded(), y: max(8, min(bounds.height - size.height - 8, top.y + 6)).rounded()))
        bubble.isHidden = false
    }
    private func hide() { lift(nil); shown = nil; said = nil; bubble.isHidden = true }
    /// What it says right now.
    var saying: String? { bubble.isHidden ? nil : bubble.words }
    /// Where that comes from.
    var source: String? { said?.link?.host() }
    /// The one you point at comes up off its plot a little.
    private func lift(_ i: Int?) {
        guard i != shown else { return }
        for (k, up) in [(shown, CGFloat(0)), (i, Self.moves ? 5 : 0)] {
            guard let k, buildings.indices.contains(k) else { continue }
            let l = buildings[k].layer, from = (l.presentation() ?? l).transform, to = CATransform3DMakeTranslation(0, up / max(0.5, scale), 0)
            CATransaction.begin(); CATransaction.setDisableActions(true); l.transform = to; CATransaction.commit()
            guard Self.moves else { continue }
            let a = CASpringAnimation(keyPath: "transform")
            a.fromValue = NSValue(caTransform3D: from); a.toValue = NSValue(caTransform3D: to)
            a.stiffness = 420; a.damping = 19; a.mass = 1; a.duration = min(a.settlingDuration, 0.7)
            l.add(a, forKey: "lift")
        }
    }
    /// Who this is, for a moment.
    private func greet(_ l: CALayer, _ since: Date?) {
        hide()
        bubble.say("Neighbor", "Moved in " + (since?.formatted(.dateTime.month().day()) ?? "today") + ", when you finished the day")
        let p = (l.presentation() ?? l).position.applying(place(scale, look)), size = bubble.frame.size
        bubble.setFrameOrigin(NSPoint(x: max(8, min(bounds.width - size.width - 8, p.x - size.width / 2)).rounded(), y: min(bounds.height - size.height - 8, p.y + 34 * scale).rounded()))
        bubble.isHidden = false
    }

    func bounce(_ l: CALayer, _ much: CGFloat) {
        guard Self.moves else { return }
        let a = CAKeyframeAnimation(keyPath: "transform")
        a.values = [(1, 1), (1 + much, 1 - much), (1 - much * 0.6, 1 + much), (1 + much * 0.3, 1 - much * 0.3), (1, 1)].map { CATransform3DMakeScale($0.0, $0.1, 1) }
        a.timingFunctions = (0..<4).map { _ in .init(name: .easeInEaseOut) }
        a.duration = 0.42
        l.add(a, forKey: "bounce")
    }
    /// Anyone round rocks and comes back up.
    func rock(_ l: CALayer, _ push: CGFloat) {
        guard Self.moves else { return }
        let n = 60, r = l.bounds.width * PipView.dot / 2, base = l.transform
        let c = CGPoint(x: (0.5 - l.anchorPoint.x) * l.bounds.width, y: PipView.middle * l.bounds.width - l.anchorPoint.y * l.bounds.height)
        let a = CAKeyframeAnimation(keyPath: "transform")
        a.values = (0...n).map { i -> CATransform3D in
            let turn = i == n ? 0 : PipView.sway(push, at: PipView.swaying * Double(i) / Double(n))
            var t = CATransform3DTranslate(base, c.x + turn * r, c.y, 0)
            t = CATransform3DRotate(t, -turn, 0, 0, 1)
            return CATransform3DTranslate(t, -c.x, -c.y, 0)
        }
        a.duration = PipView.swaying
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
    struct Dice {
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
            title.maximumNumberOfLines = 2
            layer!.backgroundColor = NSColor.white.cgColor
            layer!.cornerRadius = 12; layer!.cornerCurve = .continuous
            shadow = NSShadow()
            layer!.shadowOpacity = 0.28; layer!.shadowRadius = 9; layer!.shadowOffset = CGSize(width: 0, height: -4)
            addSubview(title); addSubview(line)
        }
        required init?(coder: NSCoder) { fatalError() }
        var words: String { title.stringValue }
        /// Two lines for a building. Everything else has just the one, and where it is from if you can read about it.
        func say(_ a: String, _ b: String, link: Bool = false) {
            title.stringValue = a; line.stringValue = b; line.isHidden = b.isEmpty
            line.textColor = link ? NSColor(srgbRed: 0.16, green: 0.42, blue: 0.86, alpha: 1) : NSColor(white: 0.4, alpha: 1)
            line.sizeToFit()
            let alone = b.isEmpty || link
            title.font = roundedFont(alone ? 12 : 13, .semibold)
            title.lineBreakMode = alone ? .byWordWrapping : .byTruncatingTail
            let t = alone ? title.cell!.cellSize(forBounds: NSRect(x: 0, y: 0, width: 250, height: 60)) : title.cell!.cellSize, w = min(alone ? 250 : 240, max(t.width, b.isEmpty ? 0 : line.frame.width)).rounded(.up)
            line.frame = NSRect(x: 12, y: 8, width: w, height: line.frame.height)
            title.frame = NSRect(x: 12, y: b.isEmpty ? 8 : line.frame.maxY + 1, width: w, height: t.height)
            setFrameSize(NSSize(width: w + 24, height: title.frame.maxY + 8))
        }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}

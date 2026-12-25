import AppKit

/// Something in the town that is not a building. A tap makes it hop, and some of it says a line.
struct Found {
    var layer: CALayer
    /// The part of the picture there is something on, as parts of its size.
    var body = CGRect(x: 0, y: 0, width: 1, height: 1)
    var line: String?, link: URL?
    /// Far away, so whatever stands in front of it is tapped first.
    var behind = false
    /// Rocks instead of hopping.
    var round = false
    /// Does something of its own instead.
    var tap: (() -> Void)?
}

extension World {
    /// What sails by where the boat would. None of these are the boat itself.
    var boat: String? { switch self { case .puddles: "paperboat"; case .camp: "canoe"; case .clouds: "aerostat-b"; case .moon: "rover0"; default: nil } }
    /// These light up what is around them at night.
    var glows: Bool { [.lights, .sweets, .camp, .moon, .mushroom, .railway].contains(self) }
}

/// What the month brings to the island: its ground and shore, the things around it, the sky and the air.
extension TownScene {
    /// Bigger as the island gets bigger, to still be seen.
    var far: CGFloat { min(1.9, max(1, 0.8 / whole)) }
    var groundName: String { let own = weather.world?.ground ?? "ground"; return TownArt.image(own, weather) == nil ? "ground" : own }
    /// The second place on the right, near the front corner.
    var corner: CGFloat { land.minY + 0.95 }
    /// A place on the grass along the front, for something small.
    var front: CGPoint { weather.world == .railway ? CGPoint(x: land.maxX + 0.32, y: land.minY + 0.95) : CGPoint(x: land.minX + max(land.width * 0.74, land.width - 4), y: land.minY - 0.42) }

    // MARK: Where a guest stays

    /// Someone is on the water or by the shore in front.
    var crowded: Bool { visitors.guests.contains { $0.guest.place != .sky && $0.guest.id != "liner" && TownArt.image($0.guest.art, weather) != nil } }

    /// The first place is in the open water at the lower left, the second at the lower right. Each is as far out as its guest is tall,
    /// so nobody stands in front of a building or hangs out of the picture.
    func stay(_ n: Int, _ g: Guest) -> CGPoint {
        let u = Self.unit, e = TownArt.extent(g.art, weather), span = TownArt.span(g.art), side = span * far, half = e.width * side / 2, high = (e.maxY - 0.5) * side + TownArt.middle(g.art) * 0.891 * far
        let edge = place(whole, middle).inverted(), low = CGPoint.zero.applying(edge), right = CGPoint(x: bounds.width, y: 0).applying(edge).x / u, room = 7 / whole / u, z: CGFloat = g.place == .land ? -0.1 : -0.5, off = (e.midX - 0.5) * side
        let wide = max(half, g.place == .land ? 0.8 * far + 1.25 : 0) + room, x = n == 0 ? low.x / u + wide - off : right - wide - off // with all of their land
        /// How high up the picture a line on the ground is at this point: along the front for the first place, along the right side for the second.
        func line(_ at: CGFloat, _ out: CGFloat) -> CGFloat {
            if n == 0 { let y = land.minY - out; return -0.227 * (at - 0.5 * y) / 0.866 + 0.393 * y }
            let x = land.maxX + out; return -0.227 * x + 0.393 * (at - 0.866 * x) / 0.5
        }
        let clear = line(x + off + (n == 0 ? half : -half) * 0.8, weather.world == .railway && n == 0 ? 0.9 : -0.76) - high * 0.94, near = line(x, g.place == .land ? 0.4 + 1.4 * far : 1.7 + 1.1 * far) + 0.891 * z
        let y = max(min(clear, near), low.y / u + room + (g.place == .land ? 0.5 * far : 0.12 * far)) - 0.891 * z
        let b = (y + 0.227 * x / 0.866) / (0.393 + 0.227 * 0.5 / 0.866) // back from the picture to the ground
        return CGPoint(x: (x - 0.5 * b) / 0.866, y: b)
    }
    /// A round bit of land by the shore for everyone who needs to stand on something.
    var greens: [CGRect] {
        visitors.guests.enumerated().filter { $0.1.guest.place == .land && TownArt.image($0.1.guest.art, weather) != nil }.map { n, g in
            let p = stay(n, g.guest), half = 0.8 * far
            return CGRect(x: p.x - half, y: p.y - half, width: half * 2, height: half * 2)
        }
    }
    private var station: CGFloat { land.minX + max(1.7, land.width * 0.2) }
    /// Along the front, no trees where something else goes.
    func taken(_ x: CGFloat) -> Bool {
        if weather.world == .railway, abs(x - station) < 1.5 { return true }
        return visitors.small?.front == true && abs(x - front.x) < 1.2
    }
    func cleared(_ y: CGFloat) -> Bool {
        let two = weather.world != nil && !weather.festive || weather.world == .railway && visitors.small?.front == true
        return two && y < corner + 0.9
    }

    // MARK: Ground

    private func slab(_ land: CGRect, _ out: CGFloat, _ round: CGFloat, _ from: CGFloat, _ to: CGFloat, _ color: CGColor, _ z: CGFloat, taper: CGFloat = 0) -> CAShapeLayer {
        let l = CAShapeLayer(), p = CGMutablePath(), steps = to > from ? 8 : 0, u = Self.unit
        for s in 0...steps {
            let k = steps == 0 ? 1 : CGFloat(s) / CGFloat(steps), up = from + (to - from) * k, out = out + taper * k, r = land.insetBy(dx: -out, dy: -out), round = min(round, r.width / 2, r.height / 2)
            p.addRoundedRect(in: r, cornerWidth: round, cornerHeight: round, transform: CGAffineTransform(a: 0.866 * u, b: -0.227 * u, c: 0.5 * u, d: 0.393 * u, tx: 0, ty: 0.891 * up * u))
        }
        l.path = p; l.fillColor = color; l.zPosition = under + z
        world.addSublayer(l)
        return l
    }
    /// Grass, beach and water around this much land. `round` is 1 for the island and smaller ones are all round.
    func lay(_ land: CGRect, round k: CGFloat) {
        func shade(_ c: CGColor, _ k: CGFloat) -> CGColor { let p = c.components!; return CGColor(srgbRed: p[0] * k, green: p[1] * k, blue: p[2] * k, alpha: 1) }
        var sand = weather.snow ? CGColor(srgbRed: 0.95, green: 0.93, blue: 0.89, alpha: 1) : CGColor(srgbRed: 0.98, green: 0.91, blue: 0.76, alpha: 1)
        if weather.dark { sand = weather.snow ? CGColor(srgbRed: 0.40, green: 0.45, blue: 0.62, alpha: 1) : CGColor(srgbRed: 0.42, green: 0.42, blue: 0.54, alpha: 1) }
        if let own = weather.world?.shore { sand = Look.color(weather.dark ? own.night : own.day).cgColor }
        // The middle of the front left plot.
        let at = Self.flat(-1.04, -1.04, -0.82), wide = 7.8 * Self.unit
        let grass = TownArt.color(groundName, weather, x: 0.5 + at.x / wide, y: 0.5 + at.y / wide) ?? sand
        func round(_ out: CGFloat, _ r: CGFloat) -> CGFloat { k == 1 ? r : land.width / 2 + out }
        if weather.world?.sea ?? true {
            let foam = slab(land, 1.95, round(1.95, 2.4), -0.5, -0.5, NSColor.white.withAlphaComponent(weather.dark ? 0.12 : 0.45).cgColor, -720)
            move(foam, "opacity", [1, 0.45, 1], 5)
            _ = slab(land, 1.55, round(1.55, 2.1), -0.5, -0.5, NSColor.white.withAlphaComponent(weather.dark ? 0.16 : 0.6).cgColor, -715)
        } else if weather.space {
            _ = slab(land, 1.6, round(1.6, 2.2), -0.5, -0.5, NSColor(srgbRed: 0.05, green: 0.03, blue: 0.14, alpha: 0.35).cgColor, -720)
        } else { // hanging in the air: earth and stone, narrower the further down
            let deep = 1.3 + 0.24 * min(land.width, land.height), steps = 14, soil = Look.color(weather.dark ? 0x5A5580 : 0xC9A17C).cgColor
            for i in 0..<steps {
                func wide(_ t: CGFloat) -> CGFloat { 1.12 - pow(t, 1.7) * (0.9 + 0.30 * min(land.width, land.height)) }
                let t = CGFloat(i + 1) / CGFloat(steps), out = wide(t), top = -0.5 - deep * CGFloat(i) / CGFloat(steps)
                _ = slab(land, out, round(out, 1.8 + t), top - deep / CGFloat(steps), top, shade(soil, 1 - 0.4 * t), -730 - CGFloat(i), taper: wide(t - 1 / CGFloat(steps)) - out)
            }
        }
        _ = slab(land, 1.25, round(1.25, 1.9), -0.5, -0.24, shade(sand, 0.86), -710)
        _ = slab(land, 1.25, round(1.25, 1.9), -0.24, -0.24, sand, -705)
        _ = slab(land, 0.72, round(0.72, 1.4), -0.26, -0.12, shade(grass, 0.88), -700)
        _ = slab(land, 0.72, round(0.72, 1.4), -0.12, -0.12, grass, -695)
    }

    // MARK: Things around the island

    /// Puts up a picture with its shadow, and it hops when tapped. Nothing at all while there is no such picture.
    @discardableResult
    func put(_ name: String, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat = -0.1, _ k: CGFloat = 1, shade: CGFloat = 0.6, line: String? = nil) -> CALayer? {
        guard TownArt.image(name, weather) != nil else { return nil }
        if shade > 0 { shadow(x, y, shade * k, z: z) }
        let l = stand(name, x, y, z, scale: k)
        world.addSublayer(l)
        found.append(Found(layer: l, body: TownArt.extent(name, weather), line: line))
        return l
    }
    func hover(_ l: CALayer, _ much: CGFloat, _ seconds: Double, ahead: Double = 0) {
        let y = l.position.y
        move(l, "position.y", [y, y + much, y], seconds, ahead: ahead)
    }
    /// A cloud to sit in.
    func nestle(_ l: CALayer, _ k: CGFloat) {
        guard let i = TownArt.image("cloud", weather) else { return }
        for (dx, s) in [(-0.10, 1.05), (0.16, 0.85)] {
            let c = CALayer(), w = l.bounds.width * k * s
            c.contents = i; c.minificationFilter = .trilinear
            c.bounds = CGRect(x: 0, y: 0, width: w, height: w)
            c.position = CGPoint(x: l.bounds.width * (0.5 + dx), y: l.bounds.height * l.anchorPoint.y + w * 0.02)
            l.addSublayer(c)
        }
    }
    /// The warm light around something at night.
    func warm(_ x: CGFloat, _ y: CGFloat, _ wide: CGFloat = 4.4, _ high: CGFloat = 3.4, z: CGFloat = 1, _ seconds: Double = 3.4) {
        guard weather.dark else { return }
        let g = CALayer()
        g.contents = weather.pink ? Self.rosy : Self.warmth
        g.bounds = CGRect(x: 0, y: 0, width: wide * Self.unit, height: high * Self.unit)
        g.position = Self.flat(x, y, z)
        g.zPosition = under - 249
        g.opacity = 0.5
        world.addSublayer(g)
        move(g, "opacity", [0.5, 0.3, 0.5], seconds)
    }

    func makeWorld() {
        guard let w = weather.world, w != .christmas else { return }
        let k = min(1.35, far), left = land.minX - 0.42, right = land.maxX + 0.36, y = land.midY, small = min(1.2, far)
        // A holiday has the right side to itself.
        let free = !(weather.holiday.map { !$0.pieces.isEmpty } ?? false), name = w.landmark
        var big: CALayer?
        switch w {
        case .puddles:
            big = put(name, land.minX - 1.1 - 1.3 * k, y - 0.5, -0.5, k, shade: 0)
            big.map { hover($0, 3, 5) }
        case .clouds:
            big = put(name, left, y, 0.45, k, shade: 0)
            if let big { shadow(left, y, 0.5, z: -0.1); hover(big, 9, 8) }
        case .railway: big = put(name, station, land.minY - 0.325, -0.24, 1, shade: 0)
        default: big = put(name, left, y, -0.1, k, shade: 0.8)
        }
        if let big {
            tree = big; landmark = (big, name)
            if w.glows { w == .railway ? warm(station, land.minY - 0.3, 4.4, 2.6, z: 0.6) : warm(left, y, 4.4, w == .camp ? 2.2 : 3.4, z: w == .camp ? 0.3 : 1, w == .camp ? 1.7 : 3.4) }
        }
        // Whoever has not got a boat yet sees what this world sends by.
        if let b = w.boat, w != .moon, !has("boat") { sail(b) }
        func sides(_ one: String, _ two: String? = nil) { if free { put(one, right, y, -0.1, small); if let two { put(two, right, corner, -0.1, small) } } }
        /// Out on the water, going a little to and fro.
        func afloat(_ name: String, _ x: CGFloat, _ y: CGFloat, _ k: CGFloat, _ n: Double) {
            // In front is where the guests are.
            guard y > land.maxY || !crowded, let l = put(name, x, y, -0.5, k, shade: 0) else { return }
            let p = l.position
            move(l, "position", [p, CGPoint(x: p.x + 9, y: p.y - 3), p].map { NSValue(point: $0) }, 26 + n * 5, ahead: n * 7)
        }
        switch w {
        case .lights:
            sides("penguin")
            afloat("iceberg", land.minX + land.width * 0.1, land.maxY + 3.2, 0.9 * far, 0)
            afloat("iceberg", land.maxX + 1.2 * far, land.minY - 3.4 * far, 0.7 * far, 1)
        case .sweets: sides("donut", "gumdrop")
        case .puddles: sides("umbrella"); puddles(); afloat("paperboat", land.minX + land.width * 0.42, land.maxY + 3.4, 0.7 * far, 2)
        case .bloom: sides("tulips", "tulips"); afloat("swan", land.minX + land.width * 0.12, land.maxY + 3.2, 0.7 * far, 0); afloat("swan", land.maxX + 1.0 * far, land.minY - 3.2 * far, 0.7 * far, 1)
        case .clouds:
            if free, let l = put("kite", right, y, 1.5, small, shade: 0) { fly(kite: l, from: CGPoint(x: right, y: y)) }
            if let l = put("aerostat-c", land.minX + land.width * 0.12, land.maxY + 2.6, 1.0, 0.7 * far, shade: 0) { hover(l, 10, 13) }
        case .beach: sides("parasol", "surfboards")
        case .camp: sides("tent", "tent-b"); smoke(left, y, 0.9)
        case .moon:
            for (x, y, k) in [(land.minX - 0.5, land.maxY + 3.3, 0.75), (land.maxX + 2.6, land.minY - 2.9, 1.2), (land.minX - 2.3, land.minY - 1.1, 0.8), (land.minX + land.width * 0.5, land.minY - 5.2, 1.0), (land.maxX - 0.4, land.maxY + 4.6, 0.8)] as [(CGFloat, CGFloat, CGFloat)] {
                guard TownArt.image("crater", weather) != nil else { break }
                if y > land.maxY, x < land.minX, visitors.small?.id == "giant" { continue } // someone is standing there
                let c = stand("crater", x, y, -0.5, scale: k * far)
                c.zPosition = under - 725
                world.addSublayer(c)
            }
            if !has("isle"), let l = put("dish", land.midX + land.width * 0.13, land.maxY + 3.9, -0.5, 0.95, shade: 0) { l.zPosition = Self.depth(land.midX, land.maxY + 3.9) }
        case .orchard: sides("crates", "hay"); put("tractor", left, land.minY + 0.7, -0.1, 0.85)
        case .mushroom: sides("hedgehog", "stump")
        case .railway: train()
        case .christmas: break
        }
    }

    /// Crosses the water in front, over and over.
    func sail(_ name: String) {
        let own = TownArt.image(name, weather) != nil
        guard own || weather.world?.sea ?? true else { return }
        let up: CGFloat = name.hasPrefix("aerostat") ? 0.5 : -0.5
        // Behind the island while someone is in front of it.
        let y = crowded ? land.maxY + 2.1 : land.minY - 2.9, from = land.minX - 8, to = land.maxX + 8
        let b = stand(own ? name : "boat", land.minX + 0.4, y, up, scale: name == "rover0" ? 1.7 : name.hasPrefix("aerostat") ? 0.7 : 0.9)
        world.addSublayer(b)
        found.append(Found(layer: b, body: TownArt.extent(own ? name : "boat", weather)))
        move(b, "position", [NSValue(point: Self.flat(from, y, up)), NSValue(point: Self.flat(to, y, up))], Double(to - from) * 2.6)
    }
    /// Comes up for air every so often.
    func swim() {
        let at = visitors.guests.count > 1 ? CGPoint(x: bounds.width * 0.49, y: bounds.height * 0.06).applying(place(whole, middle).inverted()) : Self.flat(land.maxX + 3.6, land.minY - 1.3, -0.5), side = 3.1 * Self.unit * 0.8, pool = CALayer(), w = CALayer()
        let hat: CGFloat = visitors.small?.id == "whalehat" ? side * 0.3 : 0
        pool.masksToBounds = true // the water hides what is under it
        pool.frame = CGRect(x: at.x - side / 2, y: at.y - 4, width: side, height: side + hat)
        pool.zPosition = 600
        var noon = weather; noon.light = .day // his night picture is as dark as the water
        w.contents = TownArt.image("whale", noon); w.opacity = weather.dark ? 0.55 : 1
        w.minificationFilter = .trilinear
        w.frame = CGRect(x: 0, y: -side * 0.26, width: side, height: side)
        pool.addSublayer(w)
        world.addSublayer(pool)
        whale = w
        let y = w.position.y
        move(w, "position.y", [y - side - hat, y - side - hat, y, y - 4, y, y - side - hat, y - side - hat], 24, ahead: 8, times: [0, 0.3, 0.38, 0.5, 0.62, 0.72, 1])
    }
    /// Where there is no water, the whale takes the air.
    func fly() {
        let p = (weather.space ? CGPoint(x: bounds.width * 0.62, y: bounds.height * 0.79) : CGPoint(x: bounds.width * 0.80, y: bounds.height * 0.74)).applying(place(whole, middle).inverted())
        let w = stand("whale", 0, 0, scale: 0.8 * min(1.6, far))
        w.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        w.position = p; w.zPosition = 690
        world.addSublayer(w)
        whale = w
        found.append(Found(layer: w, body: TownArt.extent("whale", weather)))
        move(w, "position", [p, CGPoint(x: p.x + 26, y: p.y + 8), CGPoint(x: p.x + 44, y: p.y - 3), CGPoint(x: p.x + 20, y: p.y - 8), p].map { NSValue(point: $0) }, 34)
        move(w, "transform.rotation.z", [0.05, -0.05, 0.05], 17)
    }

    /// On a string, from the grass up.
    private func fly(kite l: CALayer, from at: CGPoint) {
        let string = CAShapeLayer(), p = CGMutablePath(), a = Self.flat(at.x, at.y, -0.1), e = TownArt.extent("kite", weather), b = CGPoint(x: l.frame.midX, y: l.frame.minY + l.frame.height * e.minY + 6)
        p.move(to: a); p.addQuadCurve(to: b, control: CGPoint(x: b.x + 10, y: (a.y + b.y) / 2 - 8))
        string.path = p; string.fillColor = nil; string.strokeColor = NSColor(white: weather.dark ? 0.75 : 1, alpha: 0.9).cgColor; string.lineWidth = 1
        string.zPosition = l.zPosition - 0.01
        world.addSublayer(string)
        move(l, "transform.rotation.z", [-0.07, 0.08, -0.07], 5)
    }
    /// Slow puffs, one after the other.
    func smoke(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat) {
        for i in 0..<3 {
            let s = CALayer(), a = Self.flat(x, y, z), side: CGFloat = 26
            s.contents = Self.soft(NSColor(white: 1, alpha: 1), [0.5, 0.3, 0])
            s.bounds = CGRect(x: 0, y: 0, width: side, height: side)
            s.position = CGPoint(x: a.x + CGFloat(i) * 4, y: a.y + 14 + CGFloat(i) * 16)
            s.opacity = weather.dark ? 0.25 : 0.55
            s.zPosition = Self.depth(x, y) + 0.2
            world.addSublayer(s)
            let t = 7.5, lag = Double(i) * 2.5, most = Double(s.opacity)
            move(s, "position", [a, CGPoint(x: a.x + 6, y: a.y + 30), CGPoint(x: a.x + 20, y: a.y + 64)].map { NSValue(point: $0) }, t, ahead: lag, straight: true)
            move(s, "opacity", [0, most, 0], t, ahead: lag, straight: true)
            move(s, "transform.scale", [0.4, 1.7], t, ahead: lag)
        }
    }
    /// A few on the road, with the sky in them.
    private func puddles() {
        for (n, (dx, dy, r)) in [(-2.5, -1.2, 0.26), (1.1, -2.5, 0.32), (2.52, 0.9, 0.24), (-0.6, 2.5, 0.28), (-1.5, -2.45, 0.2)].enumerated() {
            let (i, j) = Self.block(n % (things.count / 4 + 1)), l = CAShapeLayer(), at = Self.flat(CGFloat(i) * Self.block + dx, CGFloat(j) * Self.block + dy, -0.09), w = r * 2 * Self.unit * 1.1
            l.path = CGPath(ellipseIn: CGRect(x: -w / 2, y: -w * 0.24, width: w, height: w * 0.48), transform: nil)
            l.fillColor = weather.colors[2].blended(withFraction: 0.35, of: weather.colors[3])!.cgColor
            l.strokeColor = NSColor(white: 1, alpha: weather.dark ? 0.15 : 0.7).cgColor; l.lineWidth = 1
            l.position = at; l.zPosition = under - 400
            world.addSublayer(l)
        }
    }

    // MARK: The train

    /// A loop of track on the shore, and a small train that never stops.
    private func train() {
        let out: CGFloat = 0.985, r = land.insetBy(dx: -out, dy: -out), round: CGFloat = 1.6, k = min(1.3, far), u = Self.unit, z: CGFloat = -0.235
        var flat = CGAffineTransform(a: 0.866 * u, b: -0.227 * u, c: 0.5 * u, d: 0.393 * u, tx: 0, ty: 0.891 * z * u)
        let loop = CGPath(roundedRect: r, cornerWidth: round, cornerHeight: round, transform: nil)
        func draw(_ p: CGPath, _ color: Int, _ z: CGFloat) {
            let l = CAShapeLayer()
            l.path = p.copy(using: &flat); l.fillColor = Look.color(color).cgColor; l.zPosition = under + z
            world.addSublayer(l)
        }
        draw(loop.copy(dashingWithPhase: 0, lengths: [0.07, 0.115]).copy(strokingWithWidth: 0.34 * k, lineCap: .butt, lineJoin: .round, miterLimit: 1), weather.dark ? 0x4A3E55 : 0xA97F5E, -690)
        for side: CGFloat in [-1, 1] {
            let o = side * 0.105 * k, rail = CGPath(roundedRect: r.insetBy(dx: o, dy: o), cornerWidth: round - o, cornerHeight: round - o, transform: nil)
            draw(rail.copy(strokingWithWidth: 0.035, lineCap: .butt, lineJoin: .round, miterLimit: 1), weather.dark ? 0x8E8CAB : 0x8A8C98, -689)
        }
        guard TownArt.image("loco3", weather) != nil, TownArt.image("wagon3", weather) != nil else { return }
        // Around to the left as seen from above, from the middle of the front.
        var way: [(at: CGPoint, far: CGFloat, turn: Int)] = [(CGPoint(x: r.midX, y: r.minY), 0, 0)]
        func to(_ p: CGPoint, _ turn: Int) { let last = way.last!; way.append((p, last.far + hypot(p.x - last.at.x, p.y - last.at.y), turn)) }
        for (n, c) in [CGPoint(x: r.maxX - round, y: r.minY + round), CGPoint(x: r.maxX - round, y: r.maxY - round), CGPoint(x: r.minX + round, y: r.maxY - round), CGPoint(x: r.minX + round, y: r.minY + round)].enumerated() {
            for i in 0...6 { let a = (CGFloat(n) - 1 + CGFloat(i) / 6) * .pi / 2; to(CGPoint(x: c.x + round * cos(a), y: c.y + round * sin(a)), i < 3 ? n : (n + 1) % 4) }
        }
        to(CGPoint(x: r.midX, y: r.minY), 0)
        let long = way.last!.far, lap = Double(long) / (0.85 * Double(k)), times = way.map { NSNumber(value: Double($0.far / long)) }
        let turns = (0..<4).map { n in way.first { $0.turn == (n + 1) % 4 && $0.far > long * CGFloat(n) / 4 - long / 8 }!.far / long }
        for i in 0..<4 {
            let name = i == 0 ? "loco" : "wagon", back = CGFloat(i) * 0.80 * k, start = -land.width * 0.12 - back
            let l = stand(name + "0", r.midX + start, r.minY, z, scale: k)
            if weather.dark, i == 0 { l.shadowColor = NSColor(srgbRed: 1, green: 0.85, blue: 0.5, alpha: 1).cgColor; l.shadowOpacity = 0.6; l.shadowRadius = 6; l.shadowOffset = .zero }
            world.addSublayer(l)
            found.append(Found(layer: l, body: TownArt.extent(name + "0", weather)))
            let ahead = lap * Double(1 - back / long)
            move(l, "position", way.map { NSValue(point: Self.flat($0.at.x, $0.at.y, z)) }, lap, ahead: ahead, times: times, straight: true)
            move(l, "zPosition", way.map { Self.depth($0.at.x, $0.at.y) }, lap, ahead: ahead, times: times, straight: true)
            move(l, "contents", [0, 1, 2, 3, 0].compactMap { TownArt.image(name + "\($0)", weather) }, lap, ahead: ahead, times: [0] + turns.map { NSNumber(value: Double($0)) } + [1], jumps: true)
            if i == 0 { steam(l) }
        }
    }
    private func steam(_ l: CALayer) {
        let w = l.bounds.width, a = CGPoint(x: w * 0.5, y: w * 0.78)
        for i in 0..<3 {
            let s = CALayer()
            s.contents = Self.soft(.white, [0.95, 0.75, 0])
            s.bounds = CGRect(x: 0, y: 0, width: w * 0.36, height: w * 0.36)
            s.position = CGPoint(x: a.x - CGFloat(i) * w * 0.12, y: a.y + CGFloat(i) * w * 0.17)
            s.opacity = weather.dark ? 0.4 : 0.85
            l.addSublayer(s)
            let t = 2.7, lag = Double(i) * 0.9
            move(s, "position.y", [a.y, a.y + w * 0.6], t, ahead: lag)
            move(s, "opacity", [0, Double(s.opacity), 0], t, ahead: lag, times: [0, 0.2, 1], straight: true)
            move(s, "transform.scale", [0.45, 1.5], t, ahead: lag)
        }
    }

    // MARK: Sky

    /// More of them, at noon too.
    func stars(_ dice: inout Dice) {
        for part in 0..<3 {
            let s = CAShapeLayer(), p = CGMutablePath()
            for _ in 0..<22 {
                let r = CGFloat(dice.roll(0.4, 1.5))
                p.addEllipse(in: CGRect(origin: clear(CGFloat(dice.roll(0, 1)), CGFloat(dice.roll(0.68, 1))), size: CGSize(width: r * 2, height: r * 2)))
            }
            s.path = p; s.fillColor = [NSColor.white, Look.color(0xCFC4FF), Look.color(0xFFE9C9)][part].cgColor; s.opacity = 0.85
            back.addSublayer(s)
            if part > 0 { move(s, "opacity", [0.85, 0.35, 0.85], 6 + Double(part) * 2) }
        }
    }
    /// Home, from up here, and the edge of the plain in front of it.
    func earth(_ at: CGPoint) {
        let e = CALayer(), side: CGFloat = 92, size = bounds.size, c = weather.colors
        e.bounds = CGRect(x: 0, y: 0, width: side, height: side); e.position = at
        var noon = weather; noon.light = .day
        if let i = TownArt.image("earth", noon) {
            e.contents = i; e.minificationFilter = .trilinear
            let box = TownArt.extent("earth", noon)
            e.position = CGPoint(x: at.x + (0.5 - box.midX) * side, y: at.y + (0.5 - box.midY) * side)
        } else {
            let g = CAGradientLayer(), r: CGFloat = 26
            g.frame = CGRect(x: side / 2 - r, y: side / 2 - r, width: r * 2, height: r * 2); g.cornerRadius = r; g.masksToBounds = true
            g.colors = [0x2E6FC9, 0x6FC0F0].map { Look.color($0).cgColor }
            e.addSublayer(g)
        }
        let glow = CALayer()
        glow.contents = Self.soft(NSColor(srgbRed: 0.55, green: 0.75, blue: 1, alpha: 1), [0.55, 0.28, 0])
        glow.bounds = CGRect(x: 0, y: 0, width: side * 1.35, height: side * 1.35); glow.position = CGPoint(x: at.x - e.position.x + side / 2, y: at.y - e.position.y + side / 2); glow.zPosition = -1
        e.addSublayer(glow); back.addSublayer(e)
        sun = e
        let plain = CAShapeLayer(), p = CGMutablePath(), w = size.width + 40, h = size.height
        p.move(to: CGPoint(x: -20, y: -20)); p.addLine(to: CGPoint(x: -20, y: h * 0.60))
        p.addQuadCurve(to: CGPoint(x: w * 0.45, y: h * 0.655), control: CGPoint(x: w * 0.2, y: h * 0.655)); p.addQuadCurve(to: CGPoint(x: w, y: h * 0.61), control: CGPoint(x: w * 0.75, y: h * 0.65))
        p.addLine(to: CGPoint(x: w, y: -20)); p.closeSubpath()
        let dust = CAGradientLayer()
        dust.frame = back.bounds.insetBy(dx: -20, dy: -20)
        dust.colors = [c[0], c[1].blended(withFraction: 0.45, of: c[2]) ?? c[1]].map(\.cgColor); dust.startPoint = CGPoint(x: 0.5, y: 0); dust.endPoint = CGPoint(x: 0.5, y: 0.64)
        plain.path = p.copy(using: [CGAffineTransform(translationX: 20, y: 20)])
        dust.mask = plain
        back.addSublayer(dust)
    }
    /// Nothing but clouds down there.
    func cloudBank() {
        guard let i = TownArt.image("cloud", weather) else { return }
        let size = bounds.size
        var dice = Dice(5)
        for n in 0..<13 {
            let t = CGFloat(n) / 12, w = 120 + 230 * t, c = CALayer() // small and far, then large and near
            c.contents = i; c.minificationFilter = .trilinear
            c.bounds = CGRect(x: 0, y: 0, width: w, height: w)
            c.position = CGPoint(x: size.width * (CGFloat((n * 5) % 13) / 12 + CGFloat(dice.roll(-0.05, 0.05))), y: size.height * (0.62 - 0.6 * t))
            c.opacity = weather.dark ? 0.55 : 0.92
            back.addSublayer(c)
            let x = c.position.x
            move(c, "position.x", [x - 12, x + 12, x - 12], 38 + Double(n * 7 % 17), ahead: Double(n) * 4)
        }
    }

    // MARK: Air

    /// One kind of small thing in the air, as the screen is told about it.
    private struct Bits {
        var pictures: [CGImage], each: Float, life: Float, speed: CGFloat, spread: CGFloat = 8, heading: CGFloat, range: CGFloat, size: CGFloat, sizes: CGFloat
        var spin: CGFloat = 0, spins: CGFloat = 0, fade: Float = 0, alpha: CGFloat = 1, alphas: Float = 0
        /// Where they start: along the top, or anywhere in this part of the picture.
        var from: CGRect?, middle: CGFloat = 0.5, wide: CGFloat = 1.2
    }
    private static func capsule(_ c: NSColor, _ w: CGFloat = 9, _ h: CGFloat = 26) -> CGImage {
        let i = CGContext(data: nil, width: Int(w), height: Int(h), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        i.setFillColor(c.cgColor); i.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: w, height: h), cornerWidth: w / 2, cornerHeight: w / 2, transform: nil)); i.fillPath()
        return i.makeImage()!
    }
    /// A seed on its parachute.
    private static let seed: CGImage = {
        let c = CGContext(data: nil, width: 44, height: 56, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.setStrokeColor(NSColor.white.cgColor); c.setLineWidth(2); c.setLineCap(.round)
        for i in 0..<7 { let a = CGFloat(i) / 6 * 2.2 + 0.47; c.move(to: CGPoint(x: 22, y: 26)); c.addLine(to: CGPoint(x: 22 + 20 * cos(a), y: 26 + 24 * sin(a))) }
        c.move(to: CGPoint(x: 22, y: 26)); c.addLine(to: CGPoint(x: 22, y: 8)); c.strokePath()
        c.setFillColor(NSColor(srgbRed: 0.72, green: 0.56, blue: 0.42, alpha: 1).cgColor); c.fillEllipse(in: CGRect(x: 18.5, y: 2, width: 7, height: 11))
        return c.makeImage()!
    }()
    private var bits: Bits? {
        let down = -CGFloat.pi / 2, low = CGRect(x: 0.1, y: 0.27, width: 0.8, height: 0.3)
        if weather.rain { return Bits(pictures: [Self.capsule(.white, 3, 26)], each: 46, life: 1.5, speed: 380, spread: 60, heading: down, range: 0, size: 0.4, sizes: 0.12, alpha: 0.42, alphas: 0.2, wide: 1.1) }
        switch weather.air {
        case .none, .gulls: return nil
        case .snow: return Bits(pictures: [Self.soft(.white, [1, 0.9, 0])], each: 7, life: 16, speed: 26, spread: 10, heading: down, range: 0.5, size: 0.055, sizes: 0.03, alphas: 0.4)
        case .petals, .leaves:
            let c = weather.air == .petals ? NSColor(srgbRed: 1, green: 0.72, blue: 0.80, alpha: 1) : NSColor(srgbRed: 0.95, green: 0.58, blue: 0.26, alpha: 1)
            return Bits(pictures: [Self.leaf(c)], each: 1.6, life: 20, speed: 24, heading: down + 0.45, range: 0.4, size: 0.28, sizes: 0.1, spin: 0.8, spins: 1.6, middle: 0.35, wide: 1.3)
        case .fireflies: return Bits(pictures: [Self.soft(NSColor(srgbRed: 1, green: 0.93, blue: 0.5, alpha: 1), [1, 0.5, 0])], each: 3, life: 4, speed: 7, heading: 0, range: .pi * 2, size: 0.09, sizes: 0.03, fade: -0.22, from: low)
        case .sprinkles: return Bits(pictures: [0xFF6B7A, 0xFFD25E, 0x8FD9C4, 0x9C8BF0].map { Self.capsule(Look.color($0)) }, each: 2.2, life: 20, speed: 22, heading: down, range: 0.4, size: 0.27, sizes: 0.06, spin: 0.7, spins: 1.8)
        case .seeds: return Bits(pictures: [Self.seed], each: 0.55, life: 34, speed: 13, spread: 5, heading: 0.28, range: 0.5, size: 0.26, sizes: 0.08, spins: 0.16, alpha: 0.95, from: CGRect(x: -0.25, y: 0.2, width: 0.75, height: 0.6))
        case .stars: return Bits(pictures: [Self.soft(.white, [1, 0.5, 0])], each: 1.5, life: 5, speed: 1.5, spread: 1, heading: down, range: .pi, size: 0.055, sizes: 0.02, fade: -0.2, from: CGRect(x: 0, y: 0.68, width: 1, height: 0.32))
        case .steam: return Bits(pictures: [Self.soft(.white, [0.35, 0.2, 0])], each: 0.5, life: 12, speed: 9, spread: 3, heading: .pi / 2 - 0.3, range: 0.3, size: 0.5, sizes: 0.2, fade: -0.045, alpha: 0.5, from: low)
        case .spores: return Bits(pictures: [Self.soft(NSColor(srgbRed: 0.62, green: 1, blue: 0.88, alpha: 1), [1, 0.45, 0])], each: 2, life: 9, speed: 8, spread: 4, heading: .pi / 2, range: 0.7, size: 0.075, sizes: 0.03, fade: -0.1, from: low)
        }
    }
    /// What falls or drifts through the air today. The screen is told once and does the rest.
    func makeAir() {
        if weather.air == .gulls { return gulls() }
        guard let b = bits else { return }
        guard Self.moves else { return still(b) }
        let e = CAEmitterLayer()
        e.frame = bounds
        e.emitterShape = .rectangle // a line turns every heading by a quarter, and then nothing comes down
        e.emitterPosition = b.from.map { CGPoint(x: bounds.width * $0.midX, y: bounds.height * $0.midY) } ?? CGPoint(x: bounds.width * b.middle, y: bounds.maxY + 8)
        e.emitterSize = b.from.map { CGSize(width: bounds.width * $0.width, height: bounds.height * $0.height) } ?? CGSize(width: bounds.width * b.wide, height: 1)
        e.emitterCells = b.pictures.map { i in
            let c = CAEmitterCell()
            c.contents = i
            c.birthRate = b.each / Float(b.pictures.count); c.lifetime = b.life
            c.velocity = b.speed; c.velocityRange = b.spread
            c.emissionLongitude = b.heading; c.emissionRange = b.range
            c.spin = b.spin; c.spinRange = b.spins
            c.scale = b.size; c.scaleRange = b.sizes
            c.alphaSpeed = b.fade; c.alphaRange = b.alphas
            c.color = NSColor.white.withAlphaComponent(b.alpha).cgColor
            return c
        }
        e.beginTime = CACurrentMediaTime() - Double(b.life) // already there when you arrive
        layer!.addSublayer(e)
    }
    /// The same air, holding its breath.
    private func still(_ b: Bits) {
        let k: CGFloat = 2, w = Int(bounds.width * k), h = Int(bounds.height * k), l = CALayer()
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        var dice = Dice(23)
        let from = b.from ?? CGRect(x: 0, y: 0, width: 1, height: 1), n = min(60, Int(b.each * b.life * 0.8))
        for i in 0..<n {
            let p = b.pictures[i % b.pictures.count], s = (b.size + b.sizes * CGFloat(dice.roll(-1, 1))) * k
            c.saveGState()
            c.translateBy(x: CGFloat(w) * (from.minX + from.width * CGFloat(dice.roll(0, 1))), y: CGFloat(h) * (from.minY + from.height * CGFloat(dice.roll(0, 1))))
            if b.spins > 0 { c.rotate(by: CGFloat(dice.roll(-1, 1)) * (b.spin > 0 ? .pi : 0.3)) }
            c.setAlpha(b.alpha * CGFloat(b.fade < 0 ? dice.roll(0.2, 1) : 1))
            c.draw(p, in: CGRect(x: -CGFloat(p.width) * s / 2, y: -CGFloat(p.height) * s / 2, width: CGFloat(p.width) * s, height: CGFloat(p.height) * s))
            c.restoreGState()
        }
        l.contents = c.makeImage(); l.contentsScale = k
        l.frame = bounds
        layer!.addSublayer(l)
    }
    /// Three of them, gliding more than they flap.
    private func gulls() {
        for i in 0..<3 {
            let g = Self.bird(18 - CGFloat(i) * 3, weather.dark ? 0.7 : 1), size = bounds.size, y = size.height * (0.70 + 0.055 * CGFloat(i))
            g.position = CGPoint(x: size.width * (0.24 + 0.17 * CGFloat(i)), y: y)
            back.addSublayer(g)
            let t = 34 + Double(i) * 9
            move(g, "position", (0...6).map { k in NSValue(point: CGPoint(x: size.width * (-0.1 + 0.2 * CGFloat(k)), y: y + (k % 2 == 0 ? 9 : -7))) }, t, ahead: t * (0.3 + 0.2 * Double(i)))
            move(g, "transform.scale.y", [1, 1, 0.35, 1, 0.35, 1], 5, ahead: Double(i) * 1.7, times: [0, 0.76, 0.82, 0.88, 0.94, 1])
        }
    }
    static func bird(_ w: CGFloat, _ light: CGFloat) -> CAShapeLayer {
        let g = CAShapeLayer(), p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: w * 0.30)); p.addQuadCurve(to: CGPoint(x: w / 2, y: w * 0.12), control: CGPoint(x: w * 0.27, y: w * 0.52)); p.addQuadCurve(to: CGPoint(x: w, y: w * 0.30), control: CGPoint(x: w * 0.73, y: w * 0.52))
        g.bounds = CGRect(x: 0, y: 0, width: w, height: w * 0.5)
        g.path = p; g.fillColor = nil; g.strokeColor = NSColor(white: light, alpha: 1).cgColor; g.lineWidth = max(1.6, w * 0.12); g.lineCap = .round; g.lineJoin = .round
        g.shadowColor = NSColor(srgbRed: 0.1, green: 0.3, blue: 0.45, alpha: 1).cgColor; g.shadowOpacity = 0.35; g.shadowRadius = 1; g.shadowOffset = CGSize(width: 0, height: -1)
        return g
    }
}

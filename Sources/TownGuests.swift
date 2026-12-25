import AppKit

extension Guest {
    /// Some guests come in pieces, so a flag or a pair of wings can move by itself. The whole picture is for when nothing moves.
    static let parts: [String: [String]] = ["pirate": ["base", "flag"], "ufo": ["base", "cow"], "dragon": ["base", "wings", "fire"], "coaster": ["base"], "chess": ["base", "knight"]]
    /// Half the size of the shadow on the grass.
    var shade: CGFloat { ["teapot": 1.15, "bigcat": 1.15, "icecream": 1.15, "llamas": 1.2, "bookbus": 1.2, "circus": 1.1, "coaster": 1.4, "chess": 1.4, "giantbot": 0.8][id] ?? 1 }
}

/// Whoever stays by the town this week, and whoever was asked back. How each of them moves is in Art/guests.md.
extension TownScene {
    func makeGuests() {
        for (n, s) in visitors.guests.prefix(2).enumerated() where TownArt.image(s.guest.art, weather) != nil { bring(n, s) }
    }
    /// One short movement on top of whatever else is going on.
    private func once(_ l: CALayer, _ key: String, _ values: [Any], _ seconds: Double, times: [NSNumber]? = nil, after: Double = 0, even: Bool = false) {
        guard Self.moves else { return }
        let a = CAKeyframeAnimation(keyPath: key)
        a.values = values; a.keyTimes = times; a.duration = seconds; a.isAdditive = true
        if even { a.timingFunction = .init(name: .easeInEaseOut) } else { a.timingFunctions = values.dropFirst().map { _ in .init(name: .easeInEaseOut) } }
        if after > 0 { a.beginTime = l.convertTime(CACurrentMediaTime(), from: nil) + after }
        l.add(a, forKey: "tap " + key)
    }

    private func bring(_ n: Int, _ s: Visitors.Stay) {
        let g = s.guest, id = g.id, k = far, u = Self.unit * k, sea = weather.world?.sea ?? true, name = g.art
        let split = Self.moves && (Guest.parts[id]?.allSatisfy { TownArt.image(name + "-" + $0, weather) != nil } ?? false)
        let l = stand(split ? name + "-base" : name, 0, 0, scale: k), box = CALayer(), foot = CGPoint(x: l.bounds.width * l.anchorPoint.x, y: l.bounds.height * l.anchorPoint.y), body = TownArt.extent(name, weather)
        // The box goes places, and the picture in it bobs, leans and hops.
        box.bounds = l.bounds; box.anchorPoint = l.anchorPoint; l.position = foot; l.zPosition = 0
        /// This far right of and above its foot, in units.
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: foot.x + x * u, y: foot.y + y * u) }
        func part(_ p: String, _ z: CGFloat = 0, around c: CGPoint? = nil) -> CALayer {
            let o = CALayer(), c = c ?? foot
            o.contents = TownArt.image(name + "-" + p, weather); o.minificationFilter = .trilinear
            o.bounds = l.bounds; o.anchorPoint = CGPoint(x: c.x / l.bounds.width, y: c.y / l.bounds.height); o.position = c; o.zPosition = z
            return o
        }
        func bob(_ much: CGFloat, _ t: Double) { move(l, "position.y", [foot.y - much * u / 2, foot.y + much * u / 2, foot.y - much * u / 2], t) }
        func lean(_ degrees: Double, _ t: Double) { let a = degrees * .pi / 180; move(l, "transform.rotation.z", [-a, a, -a], t) }
        func hop(_ much: CGFloat, _ t: Double) -> () -> Void { { [weak self, weak l] in if let l { self?.once(l, "transform.translation.y", [0, much * u, 0, much * u * 0.25, 0], t) } } }
        func dip(_ much: CGFloat, _ t: Double) -> () -> Void { { [weak self, weak l] in if let l { self?.once(l, "transform.translation.y", [0, -much * u, -much * u, 0], t) } } }
        func turn(_ degrees: [Double], _ t: Double) -> () -> Void { { [weak self, weak l] in if let l { self?.once(l, "transform.rotation.z", degrees.map { $0 * .pi / 180 }, t) } } }
        var tap: () -> Void = hop(0.08, 0.6)

        /// Three of them are hard to see at night, so a little of their day picture shines through.
        func lit(_ o: CALayer, _ art: String) {
            guard weather.dark, ["llamas", "giantbot", "dragon"].contains(id), let day = TownArt.image(art, Weather.snowyDay.clear) else { return }
            let i = CALayer(); i.contents = day; i.minificationFilter = .trilinear; i.frame = o.bounds; i.opacity = 0.42; i.zPosition = -0.5
            o.addSublayer(i)
        }
        lit(l, split ? name + "-base" : name)

        // Where it stands.
        let spot = stay(n, g)
        switch g.place {
        case .land:
            shadow(spot.x, spot.y, g.shade * k * 0.8, z: -0.12)
            box.position = Self.flat(spot.x, spot.y, -0.1); box.zPosition = Self.depth(spot.x, spot.y)
        case .sea:
            let behind = id == "liner" && sea, y = behind ? land.maxY + 2.6 + 0.9 * k : spot.y
            box.position = behind ? height(0.62, 0.575) : Self.flat(spot.x, y, -0.5); box.zPosition = Self.depth(spot.x, y)
            if !sea { harbor(box, body) }
        case .sky:
            box.position = height(n == 0 ? 0.58 : 0.23, n == 0 ? 0.74 : 0.80); box.zPosition = n == 0 ? 710 : 705
            // It hangs around the middle of its picture there.
            box.anchorPoint = CGPoint(x: body.midX, y: body.midY)
            l.anchorPoint = box.anchorPoint; l.position = CGPoint(x: l.bounds.width * body.midX, y: l.bounds.height * body.midY)
        }
        let still = box.position
        /// From one side of the picture to the other, and never out of sight for long. Whoever came back stays near their place.
        func cross(_ each: Double, rest: Double = 0) {
            let half = body.width * box.bounds.width / 2 * whole + 4
            guard n == 0 || g.place == .sky || id == "liner", g.place == .sky || sea else { return drift(0.35, 24) }
            var a: CGPoint, b: CGPoint
            if g.place == .sky { a = height(-half / bounds.width, n == 0 ? 0.79 : 0.88); b = height(1 + half / bounds.width, n == 0 ? 0.68 : 0.80) }
            else if id == "liner" { a = height(-half / bounds.width, 0.655); b = height(1 + half / bounds.width, 0.535) } // far out, and still below the sky
            else { // along the shore
                let step = CGPoint(x: 0.866, y: -0.227), mid = (still.x - middle.x) * whole + bounds.midX
                func on(_ x: CGFloat) -> CGPoint { let d = (x - mid) / whole; return CGPoint(x: still.x + d, y: still.y + d * step.y / step.x) }
                a = on(-half)
                let deep = still.applying(place(whole, middle)).y + body.height * box.bounds.height * whole // it may leave through the bottom before that
                b = on(min(bounds.width + half, mid - deep * step.x / step.y))
            }
            let t = Double((b.x - a.x) / (0.866 * Self.unit)) * each / Double(min(1.6, k))
            move(box, "position", [a, b, b].map { NSValue(point: $0) }, t + rest, ahead: Double(n) * t * 0.4, times: [0, NSNumber(value: t / (t + rest)), 1], straight: true)
        }
        /// A little to and fro.
        func drift(_ much: CGFloat, _ t: Double) {
            let d = CGPoint(x: 0.866 * u * much, y: -0.227 * u * much)
            move(box, "position", [still, CGPoint(x: still.x + d.x, y: still.y + d.y), still].map { NSValue(point: $0) }, t)
        }
        /// Under the water and up again: everything below its water line is hidden.
        let deep = (foot.y - body.minY * l.bounds.height) + body.height * l.bounds.height
        func pool() { let m = CALayer(); m.backgroundColor = .black; m.frame = CGRect(x: -u, y: body.minY * l.bounds.height, width: l.bounds.width + 2 * u, height: l.bounds.height * 1.5); box.mask = m }

        switch id {
        case "snowglobe":
            if Self.moves { flakes(l, at(0, 1.23), 0.72 * u) }
            let shake = turn([0, 3, -3, 3, -3, 0], 0.5)
            tap = { [weak self, weak l] in shake(); if let self, let l { l.sublayers?.enumerated().forEach { i, d in self.fall(d, i, at(0, 1.23), 0.72 * u, again: true) } } }
        case "pipballoon": cross(4.5); bob(0.15, 7); lean(2, 9); tap = hop(0.5, 2.4)
        case "narwhal":
            pool()
            if sea {
                let far = CGPoint(x: still.x + 0.866 * 3 * Self.unit, y: still.y - 0.227 * 3 * Self.unit)
                move(box, "position", [still, far, far, still, still].map { NSValue(point: $0) }, 26, times: [0, 0.62, 0.72, 0.88, 1])
                move(l, "position.y", [foot.y, foot.y + 0.05 * u, foot.y, foot.y + 0.05 * u, foot.y, foot.y - deep, foot.y - deep, foot.y], 26, times: [0, 0.15, 0.31, 0.46, 0.62, 0.70, 0.90, 1])
            } else { bob(0.05, 4) }
            tap = dip(deep / u * 0.6, 1.6)
        case "teapot":
            puffs(l, at(1.4, 1.5), 0.42 * u, every: 3)
            let up = hop(0.08, 0.5); tap = { [weak self, weak l] in up(); if let l { self?.burst(l, at(1.4, 1.5), 0.42 * u) } }
        case "skywhale": cross(5); bob(0.3, 10); lean(3, 10); tap = dip(0.25, 2)
        case "dino": move(l, "transform.scale.y", [1, 1.01, 1], 4); tap = turn([0, -4, -4, 0], 1.4)
        case "pirate":
            cross(3.2); bob(0.06, 5); lean(0.5, 5)
            if split {
                let flag = part("flag", around: at(-0.19, 2.25))
                l.addSublayer(flag)
                move(flag, "transform.scale.x", [1, 0.88, 1], 1.6)
                tap = { [weak self, weak flag] in if let flag { self?.once(flag, "transform.translation.y", [0, -0.35 * u, -0.35 * u, 0], 1.2) } }
            }
        case "biplane":
            cross(1.1, rest: 14); bob(0.12, 3)
            tap = { [weak self, weak l] in
                guard let self, let l else { return }
                let way = (0...16).map { CGFloat($0) / 16 * 2 * .pi }
                self.once(l, "position", way.map { NSValue(point: CGPoint(x: sin($0) * 0.9 * u, y: (1 - cos($0)) * 0.9 * u)) }, 1.8, even: true)
                self.once(l, "transform.rotation.z", way.map { Double($0) }, 1.8, even: true)
            }
        case "bigcat": move(l, "transform.scale.y", [1, 1.015, 1], 5); tap = hop(0.03, 0.8)
        case "sub":
            pool()
            if sea {
                let far = CGPoint(x: still.x + 0.866 * 2 * Self.unit, y: still.y - 0.227 * 2 * Self.unit), f = foot.y, d = foot.y - deep
                move(box, "position", [still, still, far, far, still].map { NSValue(point: $0) }, 40, times: [0, 0.38, 0.47, 0.88, 1])
                move(l, "position.y", [f, f + 0.04 * u, f, d, d, f, f + 0.04 * u, f, d, d, f], 40, times: [0, 0.17, 0.35, 0.39, 0.46, 0.5, 0.67, 0.85, 0.89, 0.96, 1])
            } else { bob(0.05, 4) }
            tap = dip(deep / u, 3)
        case "ufo":
            let s = still
            move(box, "position.x", [s.x - 0.4 * u, s.x + 0.4 * u, s.x - 0.4 * u], 8)
            var cow: CALayer?
            if split {
                let c = part("cow", -1, around: at(0, 0.3)), y = c.position.y
                box.insertSublayer(c, at: 0); cow = c
                c.position = CGPoint(x: c.position.x, y: y)
                move(c, "position.y", [y - 0.07 * u, y + 0.07 * u, y - 0.07 * u], 5)
                move(c, "transform.rotation.z", [-0.1, 0.1, -0.1], 7)
            }
            tap = { [weak self, weak l, weak cow] in
                for (n, x) in [l, cow].enumerated() { if let x { self?.once(x, "transform.translation.x", [0, -1.6 * u, -1.6 * u, 0], 1.5, times: [0, 0.17, 0.83, 1], after: Double(n) * 0.1) } }
            }
        case "llamas": move(l, "position.y", [foot.y, foot.y, foot.y + 0.03 * u, foot.y], 7, times: [0, 0.94, 0.97, 1]); tap = hop(0.1, 0.4)
        case "turtle": cross(9); bob(0.04, 6); tap = dip(0.06, 1.5)
        case "koi":
            cross(3.6); bob(0.35, 7); lean(4, 7)
            tap = { [weak self, weak l] in if let l { self?.once(l, "transform.translation.x", [0, u, 0], 2.8, times: [0, 0.15, 1]) } }
        case "circus":
            warm(spot.x, spot.y, 5 * k, 3.4 * k, z: 0.7 * k, 4)
            let up = hop(0.08, 0.6); tap = { [weak self, weak l] in up(); if let l { self?.confetti(l, at(0, 1.6)) } }
        case "liner":
            cross(5); puffs(l, at(-1.2, 2.0), 0.4 * u, every: 2.5)
            tap = { [weak self, weak l] in if let l { self?.burst(l, at(-1.2, 2.0), 0.4 * u) } }
        case "icecream", "bookbus": lean(0.5, 3); tap = hop(0.1, 0.6)
        case "dragon":
            let s = still
            move(box, "position", (0...8).map { i in let a = CGFloat(i) / 8 * 2 * .pi; return NSValue(point: CGPoint(x: s.x + sin(a) * 0.4 * u, y: s.y + sin(a * 2) * 0.15 * u)) }, 12, straight: true)
            tap = hop(0.12, 0.7)
            if split {
                let low = foot.y, wings = part("wings", -1, around: CGPoint(x: foot.x - 0.1 * u, y: low + 0.9 * u)), fire = part("fire", 1, around: CGPoint(x: foot.x + 0.75 * u, y: low + 0.95 * u))
                box.insertSublayer(wings, at: 0)
                lit(wings, name + "-wings")
                move(wings, "transform.scale.y", [1, 0.72, 1], 0.9)
                fire.opacity = 0
                l.addSublayer(fire)
                tap = { [weak self, weak l, weak fire] in
                    guard let self, let l, let fire else { return }
                    let when: [NSNumber] = [0, 0.18, 0.7, 1]
                    self.once(fire, "opacity", [0, 1, 1, 0], 1.0, times: when)
                    self.once(fire, "transform.scale", [-0.8, 0, 0, 0], 1.0, times: when)
                    self.once(l, "transform.translation.x", [0, -0.12 * u, -0.08 * u, 0], 1.0, times: when)
                }
            }
        case "elephant": lean(1, 6); tap = hop(0.06, 0.7)
        case "flamingo":
            let s = still
            move(box, "position", (0...8).map { i in let a = CGFloat(i) / 8 * 2 * .pi; return NSValue(point: CGPoint(x: s.x + sin(a) * 0.5 * u, y: s.y + (cos(a) - 1) * 0.2 * u)) }, 30, straight: true)
            bob(0.05, 3.5)
            tap = { [weak self, weak l] in if let l { self?.once(l, "transform.translation.x", [0, -0.6 * u, 0], 2) } }
        case "coaster":
            tap = hop(0.04, 0.5)
            guard split, !TownArt.coasterWay.isEmpty, TownArt.image("guest-coaster-car", weather) != nil else { break }
            let way = (TownArt.coasterWay + [TownArt.coasterWay[0]]).map { NSValue(point: at($0.0, $0.1)) }
            var cars: [CALayer] = []
            for i in 0..<3 {
                let c = stand("guest-coaster-car", 0, 0, scale: k)
                c.zPosition = 1; c.position = way[(way.count - 1 - i * 3) % (way.count - 1)].pointValue
                l.addSublayer(c); cars.append(c)
                move(c, "position", way, 9, ahead: 9 * (1 - 0.05 * Double(i)), straight: true)
            }
            tap = { [weak self] in // one quick lap
                guard Self.moves else { return }
                cars.forEach { $0.pace(1.8) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in if self != nil { cars.forEach { $0.pace(1) } } }
            }
        case "serpent": pool(); cross(4); bob(0.08, 4); tap = dip(deep / u, 2.4)
        case "giantbot": lean(0.5, 8); tap = turn([0, -3, -3, 0], 1.2)
        case "chess":
            tap = hop(0.04, 0.5)
            guard split else { break }
            let knight = part("knight"), to = CGPoint(x: foot.x - 1.16 * u, y: foot.y + 0.03 * u), top = CGPoint(x: foot.x - 0.58 * u, y: foot.y + 0.47 * u)
            l.addSublayer(knight)
            move(knight, "position", [foot, foot, top, to, to, top, foot].map { NSValue(point: $0) }, 40, times: [0, 0.485, 0.4925, 0.5, 0.985, 0.9925, 1])
            tap = { [weak self, weak knight] in
                guard let self, let knight else { return }
                let away = (knight.presentation() ?? knight).position.x < foot.x - 0.5 * u, d: CGFloat = away ? 1 : -1
                self.once(knight, "position", [.zero, CGPoint(x: d * 0.58 * u, y: 0.45 * u), CGPoint(x: d * 1.16 * u, y: -d * 0.03 * u), CGPoint(x: d * 1.16 * u, y: -d * 0.03 * u), CGPoint(x: d * 0.58 * u, y: 0.45 * u), .zero].map { NSValue(point: $0) }, 3.4, times: [0, 0.09, 0.18, 0.82, 0.91, 1])
            }
        case "noodles":
            puffs(l, at(0, 1.9), 0.22 * u, every: 4)
            let up = hop(0.06, 0.5); tap = { [weak self, weak l] in up(); if let l { self?.burst(l, at(0, 1.9), 0.22 * u) } }
        default: break
        }
        box.addSublayer(l)
        world.addSublayer(box)
        found.append(Found(layer: l, body: body, line: s.line, tap: tap))
    }

    /// This spot of the picture while all of the island is in it.
    private func height(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: bounds.width * x, y: bounds.height * y).applying(place(whole, middle).inverted()) }
    /// Whoever needs water gets a cloud to sit in, or a small pond of their own on the moon.
    private func harbor(_ box: CALayer, _ body: CGRect) {
        if !weather.space { return nestle(box, 1.05) }
        let w = body.width * box.bounds.width * 1.12, mid = CGPoint(x: body.midX * box.bounds.width, y: box.bounds.height * box.anchorPoint.y)
        for (k, c) in [(1.16, 0xB9B6D2), (1.06, 0x5C5880), (1.0, weather.dark ? 0x2C4F86 : 0x3F86BE)] as [(CGFloat, Int)] {
            let l = CAShapeLayer()
            l.path = CGPath(ellipseIn: CGRect(x: mid.x - w * k / 2, y: mid.y - w * k * 0.22, width: w * k, height: w * k * 0.44), transform: nil)
            l.fillColor = Look.color(c).cgColor
            box.addSublayer(l)
        }
    }

    // MARK: Snow, smoke and confetti

    private func flakes(_ l: CALayer, _ mid: CGPoint, _ r: CGFloat) {
        for i in 0..<12 {
            let d = CALayer(), side = 1.5 / whole
            d.backgroundColor = NSColor.white.cgColor; d.bounds = CGRect(x: 0, y: 0, width: side, height: side); d.cornerRadius = side / 2
            l.addSublayer(d)
            fall(d, i, mid, r)
        }
    }
    private func fall(_ d: CALayer, _ i: Int, _ mid: CGPoint, _ r: CGFloat, again: Bool = false) {
        let x = (CGFloat((i * 7) % 12) / 11 - 0.5) * 1.5 * r, h = (r * r - x * x).squareRoot() * 0.92, lag = Double(i % 5) * 0.08
        d.position = CGPoint(x: mid.x + x, y: mid.y - h)
        if again {
            guard Self.moves else { return }
            let a = CAKeyframeAnimation(keyPath: "position.y")
            a.values = [mid.y - h, mid.y + h, mid.y - h]; a.keyTimes = [0, 0.12, 1]; a.duration = 4 + lag * 5
            d.add(a, forKey: "again")
        } else { move(d, "position.y", [mid.y + h, mid.y - h, mid.y - h], 29, ahead: Double(i) * 0.5, times: [0, 0.31, 1], straight: true) }
    }
    private func puffs(_ l: CALayer, _ a: CGPoint, _ side: CGFloat, every: Double) {
        for i in 0..<2 {
            let s = puff(side)
            s.position = CGPoint(x: a.x + side * 0.15 * CGFloat(i), y: a.y + side * (0.35 + 0.9 * CGFloat(i))); s.opacity = i == 0 ? 0.8 : 0.4
            l.addSublayer(s)
            let t = every * 2, lag = every * Double(i)
            move(s, "position", [a, CGPoint(x: a.x + side * 0.15, y: a.y + side * 0.9), CGPoint(x: a.x + side * 0.5, y: a.y + side * 2)].map { NSValue(point: $0) }, t, ahead: lag, straight: true)
            move(s, "opacity", [0, 0.85, 0], t, ahead: lag, times: [0, 0.25, 1], straight: true)
            move(s, "transform.scale", [0.35, 1.5], t, ahead: lag)
        }
    }
    private func puff(_ side: CGFloat) -> CALayer {
        let s = CALayer()
        s.contents = Self.soft(.white, [0.9, 0.6, 0]); s.bounds = CGRect(x: 0, y: 0, width: side, height: side); s.zPosition = 2
        return s
    }
    /// Three at once.
    private func burst(_ l: CALayer, _ a: CGPoint, _ side: CGFloat) {
        guard Self.moves else { return }
        for i in 0..<3 {
            let s = puff(side), go = CAAnimationGroup(), p = CAKeyframeAnimation(keyPath: "position"), o = CAKeyframeAnimation(keyPath: "opacity"), k = CABasicAnimation(keyPath: "transform.scale")
            s.position = a; s.opacity = 0
            l.addSublayer(s)
            p.values = [a, CGPoint(x: a.x + side * (CGFloat(i) - 1) * 0.6, y: a.y + side * (1.7 + 0.3 * CGFloat(i)))].map { NSValue(point: $0) }
            o.values = [0, 0.95, 0]; o.keyTimes = [0, 0.2, 1]; k.fromValue = 0.4; k.toValue = 1.7
            go.animations = [p, o, k]; go.duration = 1.6; go.beginTime = l.convertTime(CACurrentMediaTime(), from: nil) + Double(i) * 0.12
            CATransaction.begin(); CATransaction.setCompletionBlock { s.removeFromSuperlayer() }
            s.add(go, forKey: "burst")
            CATransaction.commit()
        }
    }
    private func confetti(_ l: CALayer, _ a: CGPoint) {
        guard Self.moves else { return }
        for i in 0..<14 {
            let c = CALayer(), go = CAAnimationGroup(), p = CAKeyframeAnimation(keyPath: "position"), r = CABasicAnimation(keyPath: "transform.rotation.z"), o = CAKeyframeAnimation(keyPath: "opacity"), x = CGFloat(i) - 6.5, side = 4 / whole
            c.backgroundColor = Look.color([0xFF6B7A, 0xFFD25E, 0x8FD9C4, 0x9C8BF0][i % 4]).cgColor; c.bounds = CGRect(x: 0, y: 0, width: side, height: side * 0.6); c.cornerRadius = side * 0.15; c.position = a; c.opacity = 0; c.zPosition = 3
            l.addSublayer(c)
            p.values = (0...8).map { k in let t = CGFloat(k) / 8; return NSValue(point: CGPoint(x: a.x + x * side * 2.6 * t, y: a.y + side * (22 + CGFloat(i * 5 % 7) * 2) * t - side * 40 * t * t)) }
            r.toValue = Double(i % 2 == 0 ? 9 : -7); o.values = [1, 1, 0]; o.keyTimes = [0, 0.7, 1]
            go.animations = [p, r, o]; go.duration = 1.5
            CATransaction.begin(); CATransaction.setCompletionBlock { c.removeFromSuperlayer() }
            c.add(go, forKey: "confetti")
            CATransaction.commit()
        }
    }
}

private extension CALayer {
    /// Faster or slower from right where it is.
    func pace(_ s: Float) {
        let t = convertTime(CACurrentMediaTime(), from: nil), above = superlayer?.convertTime(CACurrentMediaTime(), from: nil) ?? CACurrentMediaTime()
        speed = s; timeOffset = t; beginTime = above
    }
}

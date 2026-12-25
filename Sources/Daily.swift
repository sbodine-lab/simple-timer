import AppKit

/// One small thing in the town is different every day. It is there to be found: nothing says so, and a tap gives one line.
/// It goes by the calendar, and all thirty have been before one comes round again.
struct Daily: Equatable {
    enum When { case always, day, night }
    let id: String, line: String
    /// Some only come with the sun or the moon. On the moon itself it is both at once.
    var when = When.always
    /// It needs the bit of grass along the front.
    var front: Bool { ["tea", "stack", "fishing", "laundry"].contains(id) }

    static let all = [
        Daily(id: "planes", line: "Pip Air, cleared for takeoff."), Daily(id: "whalehat", line: "A WHALE IN A PARTY HAT."), Daily(id: "tea", line: "Somebody's tea. Still warm."),
        Daily(id: "pink", line: "A little pink glow tonight.", when: .night), Daily(id: "kites", line: "Good wind today."), Daily(id: "stack", line: "They've got this."),
        Daily(id: "close", line: "Came in for a closer look."), Daily(id: "ducks", line: "My marching band is here."), Daily(id: "hats", line: "It's raining hats. Catch one."),
        Daily(id: "cloudpip", line: "MOM? Oh, it's a cloud.", when: .day), Daily(id: "cats", line: "Best view in town."), Daily(id: "moonface", line: "The moon is keeping us company.", when: .night),
        Daily(id: "parade", line: "Everybody out. Parade time."), Daily(id: "balloons", line: "Wait for meeeee."), Daily(id: "fishing", line: "I hope we catch a mermaid."),
        Daily(id: "shades", line: "Bright out.", when: .day), Daily(id: "taxis", line: "Taxis only today."), Daily(id: "rope", line: "One careful step at a time."),
        Daily(id: "pipper", line: "I'M IN SPACE.", when: .night), Daily(id: "bubbles", line: "Mind the roofs."), Daily(id: "laundry", line: "Wash day."),
        Daily(id: "giant", line: "Just looking."), Daily(id: "storm", line: "Tiny cloud. BIG feelings."), Daily(id: "twobows", line: "A rainbow with a best friend.", when: .day),
        Daily(id: "snail", line: "Go, tiny friend, GO."), Daily(id: "hi", line: "A wave just for you."), Daily(id: "peek", line: "A little hello before bed.", when: .night),
        Daily(id: "music", line: "I know this one. La la LAAAA."), Daily(id: "ball", line: "Whose is this?"), Daily(id: "crown", line: "The tallest one gets the crown."),
    ]
    /// Days turn over at four in the morning, like everywhere here. Each time round starts a bit further on.
    static func on(_ date: Date, in zone: TimeZone = .current) -> Daily {
        var c = Calendar(identifier: .gregorian); c.timeZone = zone
        let day = Self.day(date, c), first = c.date(from: DateComponents(year: 2026, month: 12, day: 24))!
        let n = c.dateComponents([.day], from: first, to: day).day!, round = Int((Double(n) / Double(all.count)).rounded(.down)), i = n + round * 7
        return all[(i % all.count + all.count) % all.count]
    }
    /// The day it is, also on the two nights a year when the clock is changed.
    static func day(_ date: Date, _ c: Calendar) -> Date { let today = c.startOfDay(for: date); return c.component(.hour, from: date) < 4 ? c.date(byAdding: .day, value: -1, to: today)! : today }
    /// Whether it can be seen now.
    func here(_ w: Weather) -> Bool { when == .always || (when == .night) == w.dark || w.space && id != "pink" }
    /// What a tap says. A few things are different on the moon.
    func line(_ w: Weather) -> String {
        guard w.space else { return line }
        return ["kites": "Space kites. SPACE KITES.", "cloudpip": "That rock looks familiar.", "storm": "Somebody's lost cloud.", "twobows": "Two rainbows in orbit."][id] ?? line
    }

    /// Something real that is going on takes the day's place. Whoever knows about those says so here.
    static var moment: (Date) -> Moment? = { _ in nil }
}

/// Who and what is in the town today that nobody built.
struct Visitors: Equatable {
    struct Stay: Equatable { var guest: Guest, line: String }
    var guests: [Stay] = [], small: Daily?, moment: Moment?
    /// What Pip has on, for when he is somewhere else in the picture.
    var wearing: [String] = []
    static let none = Visitors()
}
extension Game {
    var visitors: Visitors {
        let date = now(), moment = Daily.moment(date)
        return Visitors(guests: guests, small: moment == nil ? Daily.on(date) : nil, moment: moment, wearing: wearing)
    }
}

extension TownScene {
    /// This spot of the picture, as a spot of the world.
    private func over(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: bounds.width * x, y: bounds.height * y).applying(place(whole, middle).inverted()) }
    /// One point of the picture, in points of the world.
    private var pt: CGFloat { 1 / whole }
    /// This many units wide, but never smaller than this many points while you see all of the island.
    private func wide(_ units: CGFloat, _ least: CGFloat) -> CGFloat { max(units * Self.unit * min(1.5, far), least * pt) }

    func makeSmall() {
        if let m = visitors.moment { return show(m) }
        guard let d = visitors.small, d.here(weather) else { return }
        let line = d.line(weather)
        func say(_ l: CALayer, round: Bool = false, behind: Bool = false) { found.append(Found(layer: l, line: line, behind: behind, round: round)) }
        /// Goes up from the island and starts again below.
        func rise(_ l: CALayer, _ i: Int, _ n: Int, _ seconds: Double) {
            let x = (CGFloat(i) + 0.5) / CGFloat(n), a = over(0.12 + 0.76 * x, 0.36), b = over(0.12 + 0.76 * x + (i % 2 == 0 ? 0.06 : -0.04), 1.08), t = 0.3 + 0.62 * CGFloat((i * 3) % n) / CGFloat(n)
            l.position = CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
            l.zPosition = 735
            world.addSublayer(l)
            let lag = seconds * Double((i * 3) % n) / Double(n)
            move(l, "position", (0...4).map { k in let k = CGFloat(k) / 4; return NSValue(point: CGPoint(x: a.x + (b.x - a.x) * k + sin(k * 9 + CGFloat(i)) * 9 * pt, y: a.y + (b.y - a.y) * k)) }, seconds, ahead: lag, straight: true)
            move(l, "opacity", [0, 1, 1, 1], seconds, ahead: lag, times: [0, 0.07, 0.9, 1], straight: true)
            say(l)
        }
        switch d.id {
        case "taxis": break // the cars see to it themselves
        case "pink": for l in lamps { say(l.layer, behind: true) } // so do the lights, and any lamp tells
        case "whalehat":
            guard let whale else { break }
            let w = whale.bounds.width, hat = Self.sticker("wear-party", wide: w * 0.15)
            hat.position = CGPoint(x: w * 0.625, y: w * 0.325)
            hat.transform = CATransform3DMakeRotation(-0.28, 0, 0, 1)
            whale.addSublayer(hat)
            say(whale)
        case "planes":
            for i in 0..<4 {
                let l = CALayer(), left = i % 2 == 1, y = 0.60 + 0.085 * CGFloat(i), t = 21 + Double(i) * 4
                l.contents = Self.plane
                l.bounds = CGRect(x: 0, y: 0, width: (30 - CGFloat(i) * 3) * pt, height: (22.5 - CGFloat(i) * 2.2) * pt)
                l.position = over(0.2 + 0.2 * CGFloat(i), y)
                l.zPosition = 735
                l.transform = CATransform3DScale(CATransform3DMakeRotation(left ? -0.1 : 0.1, 0, 0, 1), left ? -1 : 1, 1, 1)
                world.addSublayer(l)
                let way = (0...8).map { k in let k = CGFloat(k) / 8; return NSValue(point: over(left ? 1.15 - 1.3 * k : -0.15 + 1.3 * k, y + 0.05 * sin(k * 9 + CGFloat(i)) + 0.06 * k)) }
                move(l, "position", way, t, ahead: t * (0.27 + 0.2 * Double(i)))
                say(l)
            }
        case "tea":
            let w = 1.15 * Self.unit * far, l = Self.sticker("cup", wide: w), at = front
            shadow(at.x, at.y, 0.55 * far, z: -0.1)
            l.position = Self.flat(at.x, at.y - 0.25, -0.1); l.zPosition = Self.depth(at.x, at.y)
            world.addSublayer(l); say(l)
            smoke(at.x, at.y, 0.45 * far)
        case "kites":
            for i in 0..<4 {
                let c = [0xFF6B6B, 0x5B8DEF, 0xFFC94D, 0x57C7A5][i], side = (30 - CGFloat(i % 2) * 6) * pt, k = Self.kite(c, side)
                if weather.space { // all of them on the ground
                    k.position = over([0.12, 0.86, 0.32, 0.6][i], [0.24, 0.2, 0.12, 0.07][i]); k.zPosition = 610
                    k.transform = CATransform3DScale(CATransform3DMakeRotation([1.2, -1.4, 1.9, -1.1][i], 0, 0, 1), 1, 0.75, 1)
                } else {
                    let to = over([0.2, 0.43, 0.70, 0.87][i], [0.68, 0.80, 0.72, 0.62][i]), from = Self.flat(land.minX + land.width * [0.12, 0.4, 0.68, 0.94][i], land.minY + land.height * [0.8, 0.6, 0.7, 0.4][i], 0)
                    let string = CAShapeLayer(), p = CGMutablePath()
                    p.move(to: from); p.addQuadCurve(to: to, control: CGPoint(x: (from.x + to.x) / 2 + 14 * pt, y: (from.y + to.y) / 2 - 16 * pt))
                    string.path = p; string.fillColor = nil; string.strokeColor = NSColor(white: 1, alpha: weather.dark ? 0.4 : 0.75).cgColor; string.lineWidth = 0.9 * pt; string.zPosition = 730
                    world.addSublayer(string)
                    k.position = to; k.zPosition = 736
                    k.transform = CATransform3DMakeRotation(CGFloat(i % 2 == 0 ? -0.2 : 0.2), 0, 0, 1)
                    let a = i % 2 == 0 ? -0.2 : 0.2
                    move(k, "transform.rotation.z", [a - 0.1, a + 0.12, a - 0.1], 4.4 + Double(i) * 0.7)
                }
                world.addSublayer(k); say(k)
            }
        case "stack":
            let at = front, side = 0.86 * Self.unit * far, all = CALayer(), step = side * 0.655
            shadow(at.x, at.y, 0.34 * far, z: -0.1)
            all.bounds = CGRect(x: 0, y: 0, width: side, height: side * 0.8 + step * 3); all.anchorPoint = CGPoint(x: 0.5, y: 0.02)
            all.position = Self.flat(at.x, at.y, -0.1); all.zPosition = Self.depth(at.x, at.y)
            for i in 0..<4 {
                let f = friend(i + 1, side)
                f.position = CGPoint(x: side / 2 + [0, 3, -3, 2][i] * side / 40, y: side * 0.06 + step * CGFloat(i))
                all.addSublayer(f)
                move(f, "position.x", [f.position.x - side * 0.02 * CGFloat(i), f.position.x + side * 0.02 * CGFloat(i), f.position.x - side * 0.02 * CGFloat(i)], 2.6)
            }
            world.addSublayer(all); say(all)
            move(all, "transform.rotation.z", [-0.035, 0.035, -0.035], 2.6)
        case "close":
            guard let sun else { break }
            let r = min(76, bounds.height * 0.18), at = CGPoint(x: bounds.width * 0.66, y: bounds.height * (weather.space ? 0.69 : 0.71))
            sun.opacity = 1
            if weather.space { sun.transform = CATransform3DMakeScale(2.6, 2.6, 1); sun.position = at }
            else {
                sun.bounds = CGRect(x: 0, y: 0, width: r * 2, height: r * 2); sun.cornerRadius = r; sun.position = at; sun.shadowRadius = 34
                if weather.dark { sun.mask = Self.moon(weather.moon, r) }
            }
            say(sun, behind: true)
        case "ducks":
            let y = land.minY - (weather.world == .railway ? 0.58 : 0.98), from = land.minX + 0.2, to = land.maxX - 0.2, t = Double(to - from) / 0.42
            for i in 0..<5 {
                let l = Self.sticker("wear-duck", wide: -wide(0.5, 9) * (i == 4 ? 1.35 : 1)), gap = CGFloat(4 - i) * wide(0.52, 9) / Self.unit, x = land.minX + land.width * 0.45 - gap + 1.5 // the big one goes first
                l.position = Self.flat(x, y, -0.24); l.zPosition = Self.depth(x, y)
                world.addSublayer(l); say(l)
                let lag = t * 0.6 - Double(gap) / 0.42
                move(l, "position", [NSValue(point: Self.flat(from, y, -0.24)), NSValue(point: Self.flat(to, y, -0.24))], t, ahead: lag)
                move(l, "opacity", [0, 1, 1, 0], t, ahead: lag, times: [0, 0.03, 0.97, 1], straight: true)
                move(l, "transform.rotation.z", [-0.07, 0.07, -0.07], 0.7, ahead: Double(i) * 0.2)
            }
        case "hats":
            let kinds = ["party", "tophat", "straw", "crown", "grad", "flower"]
            for i in 0..<9 {
                let l = Self.sticker("wear-" + kinds[i % 6], wide: (i % 6 == 0 || i % 6 == 5 ? 15 : 25) * pt), x = 0.08 + 0.105 * CGFloat(i), t = 22 + Double(i % 4) * 2, part = CGFloat((i * 4) % 9) / 9
                l.anchorPoint = CGPoint(x: 0.5, y: 0.5)
                l.position = over(x, 1.05 - 0.75 * part); l.zPosition = 735
                l.transform = CATransform3DMakeRotation([-0.25, 0.2, 0.05, -0.12, 0.3][i % 5], 0, 0, 1)
                world.addSublayer(l); say(l)
                move(l, "position", (0...6).map { k in let k = CGFloat(k) / 6; return NSValue(point: over(x + 0.022 * sin(k * 12 + CGFloat(i)), 1.08 - 0.88 * k)) }, t, ahead: t * Double(part))
                move(l, "opacity", [1, 1, 0], t, ahead: t * Double(part), times: [0, 0.9, 1], straight: true)
                move(l, "transform.rotation.z", [-0.3, 0.3, -0.3], 3.7 + Double(i % 3))
            }
        case "cloudpip":
            if weather.space {
                let g = CAGradientLayer(), r: CGFloat = 21, l = CALayer()
                l.bounds = CGRect(x: 0, y: 0, width: r * 2, height: r * 2); l.position = CGPoint(x: bounds.width * 0.36, y: bounds.height * 0.82)
                g.frame = l.bounds; g.cornerRadius = r; g.type = .radial; g.colors = [0xCBC8DE, 0x9A97B6, 0x6F6B90].map { Look.color($0).cgColor }
                g.startPoint = CGPoint(x: 0.35, y: 0.7); g.endPoint = CGPoint(x: 1.05, y: -0.05)
                l.addSublayer(g); l.addSublayer(eyes(r, .white, at: CGPoint(x: r, y: r)))
                back.addSublayer(l); say(l, round: false, behind: true)
                hover(l, 5, 7)
            } else if let c = sky.first { // it stays about for the day
                let x = bounds.width * 0.52
                c.position.x = x
                move(c, "position.x", [x - 34, x + 34, x - 34], 80)
                c.addSublayer(eyes(23, Look.color(0x3A4668), at: CGPoint(x: c.bounds.width * 0.5, y: c.bounds.height * 0.52)))
                found.append(Found(layer: c, body: TownArt.extent("cloud", weather), line: line, behind: true))
            }
        case "cats":
            for (i, r) in roofs(3).enumerated() {
                let l = Self.sticker("wear-cat", wide: wide(0.62, 13) * (i == 1 ? -1 : 1))
                l.position = CGPoint(x: r.at.x, y: r.at.y - 3); l.zPosition = r.z + 0.05
                world.addSublayer(l); say(l)
            }
        case "moonface", "shades":
            guard let sun else { break }
            sun.opacity = 1
            var r: CGFloat = 26
            if weather.space { r = sun.bounds.width * TownArt.extent("earth", weather).width / 2; if TownArt.image("earth", weather) == nil { r = 26 } }
            else {
                sun.bounds = CGRect(x: 0, y: 0, width: r * 2, height: r * 2); sun.cornerRadius = r; sun.mask = nil
                sun.position = CGPoint(x: bounds.width - 62, y: bounds.height - 56)
            }
            let mid = CGPoint(x: sun.bounds.midX, y: sun.bounds.midY)
            if d.id == "moonface" { sun.addSublayer(eyes(r, weather.space ? .white : Look.color(0x6B5F4A), at: mid)) }
            else {
                let g = CALayer(), side = r * 2 / 0.694
                g.contents = Icon.at(side, "wear-shades").cgImage(forProposedRect: nil, context: nil, hints: nil)
                g.frame = CGRect(x: mid.x - side / 2, y: mid.y - side * 0.397, width: side, height: side)
                sun.addSublayer(g)
            }
            say(sun, behind: true)
        case "parade":
            let y = land.minY - (weather.world == .railway ? 0.6 : 0.95), a = land.minX + 0.1 * land.width, b = land.maxX - 0.1 * land.width, hats = ["party", "tophat", "straw", "crown", "grad", "party"], side = wide(0.8, 13)
            for i in 0..<6 {
                let l = CALayer(), f = friend(i, side, [hats[i]]), gap = CGFloat(i) * side / Self.unit * 0.84, long = b - a, t = Double(long) / 0.4, x = min(b, a + long * 0.8 - gap)
                l.bounds = f.bounds; l.anchorPoint = f.anchorPoint; f.position = CGPoint(x: side / 2, y: side * 0.06); l.addSublayer(f)
                l.position = Self.flat(x, y, -0.24); l.zPosition = Self.depth(x, y) - CGFloat(i) * 0.01
                world.addSublayer(l); say(l, round: true)
                move(l, "position", [a, b].map { NSValue(point: Self.flat($0, y, -0.24)) }, t, ahead: t - Double(gap) / 0.4)
                move(l, "opacity", [0, 1, 1, 0], t, ahead: t - Double(gap) / 0.4, times: [0, 0.05, 0.95, 1], straight: true)
                move(f, "position.y", [side * 0.06, side * 0.06 + 4, side * 0.06], 0.6, ahead: Double(i) * 0.3)
            }
        case "balloons":
            for i in 0..<7 { rise(Self.balloon([0xFF5A6E, 0x5B8DEF, 0xFFC94D, 0x57C7A5, 0xB28CF5][i % 5], (19 + CGFloat(i % 3) * 3) * pt), i, 7, 30) }
        case "bubbles":
            for i in 0..<10 {
                let l = CALayer(), side = (13 + CGFloat((i * 7) % 5) * 4) * pt
                l.contents = Self.bubble; l.bounds = CGRect(x: 0, y: 0, width: side, height: side)
                rise(l, i, 10, 24)
            }
        case "fishing":
            let k = far, x = front.x, y = land.minY - (weather.world == .railway ? 0.5 : 1.0), side = 0.86 * Self.unit * k, f = friend(2, side, ["straw"]), at = Self.flat(x, y, -0.24), hook = Self.flat(x - 0.4 * k, y - 1.5 * k, -0.5)
            shadow(x, y, 0.36 * k, z: -0.24)
            f.position = at; f.zPosition = Self.depth(x, y)
            world.addSublayer(f); say(f, round: true)
            let rod = CAShapeLayer(), p = CGMutablePath(), tip = CGPoint(x: at.x - 27 * k, y: at.y + 34 * k), string = CAShapeLayer(), q = CGMutablePath()
            p.move(to: CGPoint(x: at.x - 6 * k, y: at.y + 7 * k)); p.addQuadCurve(to: tip, control: CGPoint(x: at.x - 13 * k, y: at.y + 30 * k))
            rod.path = p; rod.fillColor = nil; rod.strokeColor = Look.color(weather.dark ? 0x8A6A58 : 0x9A6B4B).cgColor; rod.lineWidth = 2 * k; rod.lineCap = .round; rod.zPosition = f.zPosition + 0.1
            q.move(to: tip); q.addLine(to: CGPoint(x: hook.x, y: hook.y + 3 * k))
            string.path = q; string.strokeColor = NSColor(white: 1, alpha: 0.8).cgColor; string.lineWidth = 0.8 * k; string.zPosition = f.zPosition + 0.1
            world.addSublayer(string); world.addSublayer(rod)
            ring(hook, 9 * k, f.zPosition + 0.05)
            let bob = CALayer()
            bob.bounds = CGRect(x: 0, y: 0, width: 6 * k, height: 6 * k); bob.cornerRadius = 3 * k; bob.backgroundColor = Look.color(0xFA4761).cgColor; bob.position = CGPoint(x: hook.x, y: hook.y + 1); bob.zPosition = f.zPosition + 0.15
            world.addSublayer(bob); hover(bob, 1.6 * k, 2.4)
        case "rope":
            let two = ropes()
            let a = two.0, b = two.1, sag = 7 * far, side = wide(0.74, 13), line = CAShapeLayer(), p = CGMutablePath()
            func at(_ t: CGFloat) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t - sag * 4 * t * (1 - t)) }
            p.move(to: a); for i in 1...16 { p.addLine(to: at(CGFloat(i) / 16)) }
            line.path = p; line.fillColor = nil; line.strokeColor = Look.color(weather.dark ? 0xC9B79C : 0x7A5A45).cgColor; line.lineWidth = 1.6; line.zPosition = 640
            world.addSublayer(line)
            let f = friend(4, side), l = CALayer()
            l.bounds = f.bounds; l.anchorPoint = f.anchorPoint; f.position = CGPoint(x: side / 2, y: side * 0.06); l.addSublayer(f)
            l.position = at(0.42); l.zPosition = 641
            world.addSublayer(l); say(l, round: true)
            let way = (0...10).map { 0.12 + 0.76 * CGFloat($0) / 10 }
            move(l, "position", (way + way.reversed().dropFirst()).map { NSValue(point: at($0)) }, 30, straight: true)
            move(l, "transform.rotation.z", [-0.12, 0.14, -0.08, 0.12, -0.12], 5.2)
        case "laundry":
            let at = front, k = far, wide = 1.7 * k, high = 0.95 * k, a = Self.flat(at.x - wide / 2, at.y, high - 0.1), b = Self.flat(at.x + wide / 2, at.y, high - 0.1), z = Self.depth(at.x, at.y) + 0.2
            for x in [at.x - wide / 2, at.x + wide / 2] {
                shadow(x, at.y, 0.14 * k, z: -0.1)
                let pole = CAShapeLayer(), p = CGMutablePath()
                p.move(to: Self.flat(x, at.y, -0.1)); p.addLine(to: Self.flat(x, at.y, high))
                pole.path = p; pole.strokeColor = Look.color(weather.dark ? 0x7F6A6B : 0xB98A64).cgColor; pole.lineWidth = 3 * k; pole.lineCap = .round; pole.zPosition = z
                world.addSublayer(pole)
            }
            func on(_ t: CGFloat) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t - 5 * k * 4 * t * (1 - t)) }
            let string = CAShapeLayer(), p = CGMutablePath()
            p.move(to: a); for i in 1...12 { p.addLine(to: on(CGFloat(i) / 12)) }
            string.path = p; string.fillColor = nil; string.strokeColor = NSColor(white: weather.dark ? 0.8 : 1, alpha: 1).cgColor; string.lineWidth = 1.2 * k; string.zPosition = z
            world.addSublayer(string)
            for (i, (name, w)) in [("wear-scarf", 0.46), ("wear-party", 0.22), ("wear-bow", 0.32), ("wear-straw", 0.40)].enumerated() {
                let l = Self.sticker(name, wide: CGFloat(w) * Self.unit * k)
                l.anchorPoint = CGPoint(x: 0.5, y: 0.96); l.position = on([0.17, 0.41, 0.62, 0.84][i]); l.zPosition = z + 0.1
                world.addSublayer(l); say(l)
                move(l, "transform.rotation.z", [-0.12, 0.13, -0.12], 2.8 + Double(i) * 0.3)
            }
        case "giant":
            let top = Self.flat(land.minX, land.maxY).applying(place(whole, middle)), side: CGFloat = 236, l = CALayer() // his eyes just over the trees
            l.contents = Icon.fit(side, "giant " + visitors.wearing.joined(separator: "+")) { Pip.picture(.happy, visitors.wearing) }.cgImage(forProposedRect: nil, context: nil, hints: nil)
            l.bounds = CGRect(x: 0, y: 0, width: side, height: side); l.anchorPoint = CGPoint(x: 0.5, y: 0.06)
            l.position = CGPoint(x: max(bounds.width * 0.6, top.x), y: top.y - side * 0.17) // past the name of the town
            l.opacity = weather.dark ? 0.92 : 1
            back.addSublayer(l)
            found.append(Found(layer: l, body: CGRect(x: 0.15, y: 0.06, width: 0.7, height: 0.68), line: line, behind: true, round: true))
            hover(l, 5, 6)
        case "storm":
            guard let r = roofs(1).first, let i = TownArt.image("cloud", weather.space ? weather : { var w = weather; w.light = .night; return w }()) else { break }
            let k = max(min(1.5, far), 0.55 * pt), l = CALayer(), w = 62 * k
            l.contents = i; l.bounds = CGRect(x: 0, y: 0, width: w, height: w); l.position = CGPoint(x: r.at.x, y: r.at.y + 27 * k); l.zPosition = 645
            world.addSublayer(l)
            found.append(Found(layer: l, body: CGRect(x: 0.05, y: 0.25, width: 0.9, height: 0.5), line: line))
            hover(l, 2, 4)
            guard !weather.space else { break }
            for n in 0..<6 {
                let d = CALayer(), x = r.at.x + (CGFloat(n) - 2.5) * 6 * k, y = r.at.y + 18 * k
                d.backgroundColor = Look.color(weather.dark ? 0x9DB8E8 : 0x5E9BE0).cgColor; d.bounds = CGRect(x: 0, y: 0, width: 1.6 * k, height: 7 * k); d.cornerRadius = 0.8 * k
                d.position = CGPoint(x: x, y: y - CGFloat((n * 5) % 6) * 4 * k); d.zPosition = 644
                world.addSublayer(d)
                move(d, "position.y", [y, y - 26 * k], 0.8, ahead: Double((n * 5) % 6) * 0.13)
                move(d, "opacity", [0, 1, 1, 0], 0.8, ahead: Double((n * 5) % 6) * 0.13, straight: true)
            }
        case "twobows":
            rainbow(); rainbow(1)
            let l = CALayer()
            l.frame = CGRect(x: bounds.width * 0.02, y: bounds.height * 0.56, width: bounds.width * 0.88, height: bounds.width * 0.4) // the sky under them
            back.addSublayer(l); say(l, behind: true)
        case "snail":
            let y = land.minY - (weather.world == .railway ? 0.6 : 0.98), x = front.x > land.maxX ? land.maxX - 1 : front.x, l = Self.sticker("wear-snail", wide: -wide(0.75, 15))
            shadow(x, y, 0.3 * far, z: -0.24)
            l.position = Self.flat(x, y, -0.24); l.zPosition = Self.depth(x, y)
            world.addSublayer(l); say(l)
            move(l, "transform.scale.x", [1, 1.06, 1], 3)
        case "hi":
            let l = weather.dark || weather.space ? Self.letters(stars: true) : Self.letters(stars: false)
            l.position = CGPoint(x: bounds.width * 0.60, y: bounds.height * 0.89)
            if !Self.moves { sky.first?.position.x = bounds.width * 0.24 }
            back.addSublayer(l); say(l, behind: true)
            if l.name == "stars" { move(l, "opacity", [1, 0.6, 1], 5) } else { move(l, "position.x", [l.position.x - 5, l.position.x + 5, l.position.x - 5], 20) }
        case "pipper":
            let l = CALayer(), r: CGFloat = 27, lines = CAShapeLayer(), dots = CAShapeLayer(), p = CGMutablePath(), q = CGMutablePath(), n = 9
            l.bounds = CGRect(x: 0, y: 0, width: r * 2 + 8, height: r * 2 + 8); l.position = CGPoint(x: bounds.width * 0.60, y: bounds.height * 0.86)
            let c = r + 4
            for i in 0..<n {
                let a = CGFloat(i) / CGFloat(n) * 2 * .pi + 0.3, s = CGPoint(x: c + r * cos(a), y: c + r * sin(a)), d: CGFloat = i % 3 == 0 ? 2.1 : 1.5
                if i == 0 { p.move(to: s) } else { p.addLine(to: s) }
                q.addEllipse(in: CGRect(x: s.x - d, y: s.y - d, width: d * 2, height: d * 2))
            }
            p.closeSubpath()
            for x in [-7, 6] as [CGFloat] { q.addRoundedRect(in: CGRect(x: c + x - 1.9, y: c - 1, width: 3.8, height: 9), cornerWidth: 1.9, cornerHeight: 1.9) }
            lines.path = p; lines.fillColor = nil; lines.strokeColor = NSColor(white: 1, alpha: 0.35).cgColor; lines.lineWidth = 0.8
            dots.path = q; dots.fillColor = NSColor.white.cgColor; dots.shadowColor = NSColor.white.cgColor; dots.shadowRadius = 3; dots.shadowOpacity = 0.8; dots.shadowOffset = .zero
            l.addSublayer(lines); l.addSublayer(dots)
            back.addSublayer(l); say(l, behind: true)
            move(dots, "opacity", [1, 0.65, 1], 4)
        case "peek":
            let spots = woods.sorted { $0.y < $1.y }.filter { $0.x > land.minX }
            for i in 0..<min(4, spots.count) {
                let at = spots[i * max(1, min(spots.count / 4, 3))], r = wide(0.25, 7), l = CALayer()
                l.bounds = CGRect(x: 0, y: 0, width: r * 2, height: r * 1.4)
                l.position = Self.flat(at.x, at.y, 0.36); l.zPosition = Self.depth(at.x, at.y) + 0.05
                l.addSublayer(eyes(r, .white, at: CGPoint(x: r, y: r * 0.6)))
                world.addSublayer(l); say(l)
                move(l, "opacity", [1, 1, 0, 0, 1], 9 + Double(i) * 2, ahead: Double(i) * 3, times: [0, 0.6, 0.62, 0.8, 0.82], straight: true)
            }
        case "music":
            for (n, r) in roofs(2).enumerated() where n == 0 || roofs(2).count > 1 {
                for i in 0..<3 {
                    let k = max(min(1.6, far), 0.75 * pt), l = CALayer(), side = (15 + CGFloat(i % 2) * 3) * k, a = CGPoint(x: r.at.x + (CGFloat(i) - 1) * 7 * k, y: r.at.y + 2)
                    l.contents = Self.note(i % 2 == 0, weather.dark || weather.space ? 0xFFFFFF : [0x6A5FC4, 0xE0526B, 0x2F8F7C][i]); l.bounds = CGRect(x: 0, y: 0, width: side, height: side)
                    l.position = CGPoint(x: a.x + (i % 2 == 0 ? 5 : -5) * k, y: a.y + (10 + CGFloat(i) * 15) * k); l.zPosition = 645
                    world.addSublayer(l); say(l)
                    let t = 6.0, lag = Double(i) * 2 + Double(n)
                    move(l, "position", (0...4).map { q in let q = CGFloat(q) / 4; return NSValue(point: CGPoint(x: a.x + sin(q * 7 + CGFloat(i)) * 8 * k, y: a.y + 58 * k * q)) }, t, ahead: lag, straight: true)
                    move(l, "opacity", [0, 1, 1, 0], t, ahead: lag, straight: true)
                }
            }
        case "ball":
            let r = 15 * pt, p = visitors.guests.isEmpty ? over(0.42, 0.13) : over(0.60, 0.10), l = CALayer(), side = r * 2 / 0.694
            ring(CGPoint(x: p.x, y: p.y - r * 0.55), r * 1.5, 603)
            l.contents = Icon.at(r * 2 * whole / 0.694, "ball-beach-body").cgImage(forProposedRect: nil, context: nil, hints: nil)
            l.bounds = CGRect(x: 0, y: 0, width: side, height: side); l.anchorPoint = CGPoint(x: 0.5, y: 0.397)
            l.position = p; l.zPosition = 604
            world.addSublayer(l)
            found.append(Found(layer: l, body: CGRect(x: 0.15, y: 0.05, width: 0.7, height: 0.7), line: line))
            hover(l, 2.5 * pt, 3.4)
            move(l, "transform.rotation.z", [-0.35, 0.4, -0.35], 9)
        case "crown":
            guard let t = tallest else { break }
            let l = Self.sticker("wear-crown", wide: wide(0.66, 17))
            l.position = CGPoint(x: t.at.x, y: t.at.y - 3); l.zPosition = t.z + 0.06
            world.addSublayer(l); say(l)
        default: break
        }
    }

    // MARK: Where things sit

    /// The very top of a building, or of a lamp while there are none.
    private func top(_ b: (layer: CALayer, name: String, spot: CGPoint, scale: CGFloat, thing: Thing, high: CGFloat)) -> (at: CGPoint, z: CGFloat) {
        let l = b.layer, p = TownArt.peak(b.name, weather)
        return (CGPoint(x: l.position.x + (p.x - l.anchorPoint.x) * l.bounds.width, y: l.position.y + (p.y - l.anchorPoint.y) * l.bounds.height), l.zPosition)
    }
    /// The same building comes in other colors ("hall-b") and in a grand size ("hall-l"), and only the size changes its shape.
    private static func plain(_ name: String) -> String { ["-b", "-c", "-h"].contains { name.hasSuffix($0) } ? String(name.dropLast(2)) : name }
    private static func kind(_ name: String) -> String { String(name.prefix { $0 != "-" }) }
    /// The newest ones people would notice, not right next to each other.
    private func roofs(_ n: Int) -> [(at: CGPoint, z: CGFloat)] {
        let good = buildings.filter { !["balloon", "wheel", "flag"].contains(Self.kind($0.name)) && $0.thing.flag == false }.map(top)
        var out: [(at: CGPoint, z: CGFloat)] = []
        for g in good.reversed() where out.count < n && !out.contains(where: { hypot($0.at.x - g.at.x, $0.at.y - g.at.y) < 70 }) { out.append(g) }
        return out.isEmpty ? lamps.prefix(n).map { (CGPoint(x: $0.layer.position.x, y: $0.layer.position.y + 0.80 * 0.891 * Self.unit), $0.layer.zPosition) } : out
    }
    private var tallest: (at: CGPoint, z: CGFloat)? { buildings.max { $0.layer.bounds.height * $0.high < $1.layer.bounds.height * $1.high }.map(top) ?? roofs(1).first }
    /// Two high places a good walk apart.
    private func ropes() -> (CGPoint, CGPoint) {
        let tops = buildings.suffix(40).filter { Self.kind($0.name) != "balloon" }.map { top($0).at }
        var best: (CGPoint, CGPoint)?, least = CGFloat.infinity
        for a in tops { for b in tops where b.x - a.x > 62 * far && b.x - a.x < 190 * far { let off = abs(a.y - b.y) + abs(b.x - a.x - 110 * far) * 0.3; if off < least { least = off; best = (a, b) } } }
        if let best, least < 60 * far { return best }
        let l = lamps.prefix(3).map { CGPoint(x: $0.layer.position.x, y: $0.layer.position.y + 0.80 * 0.891 * Self.unit) } // the two at the front
        return (l[0], l[2])
    }

    // MARK: Made here

    private static var cuts: [String: CGImage] = [:]
    /// One of the app's own small pictures, cut to its edges and standing on its foot. A width below zero looks the other way.
    static func sticker(_ name: String, wide: CGFloat) -> CALayer {
        let l = CALayer()
        l.anchorPoint = CGPoint(x: 0.5, y: 0)
        if cuts[name] == nil, let i = Icon.image(name).cgImage(forProposedRect: nil, context: nil, hints: nil), i.width > 1 { cuts[name] = trim(i) }
        guard let i = cuts[name] else { return l }
        let w = abs(wide)
        l.contents = i; l.minificationFilter = .trilinear
        l.bounds = CGRect(x: 0, y: 0, width: w, height: w * CGFloat(i.height) / CGFloat(i.width))
        if wide < 0 { l.transform = CATransform3DMakeScale(-1, 1, 1) }
        return l
    }
    private static func trim(_ i: CGImage) -> CGImage? {
        let n = 128
        var a = [UInt8](repeating: 0, count: n * n)
        CGContext(data: &a, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)?.draw(i, in: CGRect(x: 0, y: 0, width: n, height: n))
        var box = CGRect.null
        for y in 0..<n { for x in 0..<n where a[y * n + x] > 24 { box = box.union(CGRect(x: x, y: y, width: 1, height: 1)) } }
        guard !box.isNull else { return nil }
        let k = CGFloat(i.width) / CGFloat(n)
        return i.cropping(to: box.applying(.init(scaleX: k, y: k)))
    }
    /// Another round one, in another color.
    func friend(_ n: Int, _ side: CGFloat, _ wearing: [String] = []) -> CALayer {
        let tones = Pip.Tone.allCases, tone = tones[n % min(5, tones.count)], l = CALayer(), wear = wearing + tone.mark
        l.contents = Icon.fit(80, "neighbour " + tone.rawValue + wearing.joined()) { Pip.picture(.happy, wear) }.cgImage(forProposedRect: nil, context: nil, hints: nil)
        l.minificationFilter = .trilinear
        l.bounds = CGRect(x: 0, y: 0, width: side, height: side); l.anchorPoint = CGPoint(x: 0.5, y: 0.06)
        return l
    }
    /// Pip's eyes on something round of this size, blinking now and then.
    private func eyes(_ r: CGFloat, _ color: NSColor, at mid: CGPoint) -> CALayer {
        let side = r * 2 / 0.694, l = CALayer(), m = CALayer()
        m.contents = Icon.at(side, "eyes-happy").cgImage(forProposedRect: nil, context: nil, hints: nil)
        l.bounds = CGRect(x: 0, y: 0, width: side, height: side); m.frame = l.bounds
        l.anchorPoint = CGPoint(x: 0.5, y: 0.45); l.position = CGPoint(x: mid.x, y: mid.y + side * 0.053)
        l.backgroundColor = color.cgColor; l.mask = m
        move(l, "transform.scale.y", [1, 1, 0.08, 1], 5.3, times: [0, 0.94, 0.97, 1])
        return l
    }
    /// Where something floats, if there is water.
    private func ring(_ at: CGPoint, _ r: CGFloat, _ z: CGFloat) {
        guard weather.world?.sea ?? true else { return }
        let l = CAShapeLayer()
        l.path = CGPath(ellipseIn: CGRect(x: -r, y: -r * 0.45, width: r * 2, height: r * 0.9), transform: nil)
        l.fillColor = NSColor(white: 1, alpha: weather.dark ? 0.12 : 0.4).cgColor; l.position = at; l.zPosition = z
        world.addSublayer(l)
        move(l, "transform.scale", [1, 1.12, 1], 3.4)
    }
    private static func paint(_ w: Int, _ h: Int, _ draw: (CGContext) -> Void) -> CGImage {
        let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        draw(c)
        return c.makeImage()!
    }
    private static let plane = paint(120, 90) { c in
        func f(_ p: [(CGFloat, CGFloat)], _ color: Int) { c.setFillColor(Look.color(color).cgColor); c.move(to: CGPoint(x: p[0].0, y: p[0].1)); p.dropFirst().forEach { c.addLine(to: CGPoint(x: $0.0, y: $0.1)) }; c.closePath(); c.fillPath() }
        c.setShadow(offset: CGSize(width: 0, height: -2), blur: 5, color: NSColor(srgbRed: 0.1, green: 0.2, blue: 0.4, alpha: 0.3).cgColor)
        f([(116, 56), (6, 82), (34, 48)], 0xFFFFFF); c.setShadow(offset: .zero, blur: 0, color: nil)
        f([(116, 56), (34, 48), (40, 14), (54, 40)], 0xC9D6EA); f([(116, 56), (54, 40), (84, 20)], 0xF1F5FC)
    }
    private static let bubble = paint(96, 96) { c in
        let g = CGGradient(colorsSpace: nil, colors: [NSColor(white: 1, alpha: 0.02), NSColor(srgbRed: 0.72, green: 0.88, blue: 1, alpha: 0.22), NSColor(srgbRed: 0.93, green: 0.70, blue: 0.95, alpha: 0.7), NSColor(srgbRed: 0.78, green: 0.86, blue: 1, alpha: 0.95)].map(\.cgColor) as CFArray, locations: [0, 0.6, 0.9, 1])!
        c.addEllipse(in: CGRect(x: 3, y: 3, width: 90, height: 90)); c.clip()
        c.drawRadialGradient(g, startCenter: CGPoint(x: 48, y: 48), startRadius: 0, endCenter: CGPoint(x: 48, y: 48), endRadius: 45, options: [])
        c.setFillColor(NSColor(white: 1, alpha: 0.9).cgColor); c.translateBy(x: 31, y: 67); c.rotate(by: 0.7); c.fillEllipse(in: CGRect(x: -11, y: -5, width: 22, height: 10))
    }
    private static func balloon(_ color: Int, _ w: CGFloat) -> CALayer {
        let l = CALayer(), base = Look.color(color)
        l.contents = paint(80, 200) { c in
            c.setStrokeColor(NSColor(white: 1, alpha: 0.9).cgColor); c.setLineWidth(2); c.move(to: CGPoint(x: 40, y: 104)); c.addCurve(to: CGPoint(x: 42, y: 4), control1: CGPoint(x: 24, y: 70), control2: CGPoint(x: 56, y: 44)); c.strokePath()
            let p = CGMutablePath(); p.addEllipse(in: CGRect(x: 4, y: 108, width: 72, height: 86)); p.move(to: CGPoint(x: 40, y: 112)); p.addLine(to: CGPoint(x: 33, y: 101)); p.addLine(to: CGPoint(x: 47, y: 101)); p.closeSubpath()
            c.addPath(p); c.clip()
            let g = CGGradient(colorsSpace: nil, colors: [base.blended(withFraction: 0.45, of: .white)!, base, base.blended(withFraction: 0.18, of: .black)!].map(\.cgColor) as CFArray, locations: [0, 0.55, 1])!
            c.drawRadialGradient(g, startCenter: CGPoint(x: 28, y: 168), startRadius: 0, endCenter: CGPoint(x: 38, y: 150), endRadius: 56, options: [.drawsAfterEndLocation])
        }
        l.bounds = CGRect(x: 0, y: 0, width: w, height: w * 2.5); l.minificationFilter = .trilinear
        return l
    }
    private static func kite(_ color: Int, _ w: CGFloat) -> CALayer {
        let l = CALayer(), base = Look.color(color)
        l.contents = paint(120, 260) { c in
            func f(_ p: [(CGFloat, CGFloat)], _ q: NSColor) { c.setFillColor(q.cgColor); c.move(to: CGPoint(x: p[0].0, y: p[0].1)); p.dropFirst().forEach { c.addLine(to: CGPoint(x: $0.0, y: $0.1)) }; c.closePath(); c.fillPath() }
            c.setStrokeColor(NSColor(white: 1, alpha: 0.95).cgColor); c.setLineWidth(3); c.move(to: CGPoint(x: 60, y: 112)); c.addCurve(to: CGPoint(x: 62, y: 8), control1: CGPoint(x: 28, y: 76), control2: CGPoint(x: 92, y: 44)); c.strokePath()
            for (x, y) in [(47, 78), (68, 50), (72, 24)] as [(CGFloat, CGFloat)] { f([(x - 11, y + 6), (x + 11, y - 6), (x + 11, y + 6), (x - 11, y - 6)], base.blended(withFraction: 0.35, of: .white)!) }
            let light = base.blended(withFraction: 0.28, of: .white)!, dark = base.blended(withFraction: 0.12, of: .black)!
            f([(60, 254), (12, 200), (60, 200)], light); f([(60, 254), (108, 200), (60, 200)], base); f([(12, 200), (60, 112), (60, 200)], base); f([(108, 200), (60, 112), (60, 200)], dark)
        }
        l.bounds = CGRect(x: 0, y: 0, width: w, height: w * 260 / 120); l.anchorPoint = CGPoint(x: 0.5, y: 0.77); l.minificationFilter = .trilinear
        return l
    }
    private static func note(_ one: Bool, _ color: Int) -> CGImage {
        paint(64, 64) { c in
            c.setFillColor(Look.color(color).cgColor); c.setStrokeColor(Look.color(color).cgColor); c.setLineWidth(5); c.setLineCap(.round); c.setLineJoin(.round)
            func head(_ x: CGFloat, _ y: CGFloat) { c.saveGState(); c.translateBy(x: x, y: y); c.rotate(by: 0.35); c.fillEllipse(in: CGRect(x: -9, y: -7, width: 18, height: 14)); c.restoreGState() }
            if one { head(24, 13); c.move(to: CGPoint(x: 31, y: 15)); c.addLine(to: CGPoint(x: 31, y: 56)); c.addQuadCurve(to: CGPoint(x: 46, y: 36), control: CGPoint(x: 46, y: 50)); c.strokePath() }
            else { head(14, 11); head(44, 15); c.move(to: CGPoint(x: 21, y: 13)); c.addLine(to: CGPoint(x: 21, y: 50)); c.addLine(to: CGPoint(x: 51, y: 56)); c.addLine(to: CGPoint(x: 51, y: 18)); c.strokePath() }
        }
    }
    /// "hi", written by a small plane, or by the stars once it is dark.
    private static func letters(stars: Bool) -> CALayer {
        let l = CALayer(), strokes: [[(CGFloat, CGFloat)]] = [[(6, 40), (6, 24), (6, 6)], [(6, 17), (12, 24), (20, 24), (24, 17), (24, 6)], [(38, 24), (38, 15), (38, 6)]], dot = CGPoint(x: 38, y: 35)
        l.bounds = CGRect(x: 0, y: 0, width: 46, height: 46)
        if stars {
            let lines = CAShapeLayer(), dots = CAShapeLayer(), p = CGMutablePath(), q = CGMutablePath()
            for s in strokes { for (i, a) in s.enumerated() { let a = CGPoint(x: a.0, y: a.1), r: CGFloat = i == 0 ? 1.9 : 1.4; if i == 0 { p.move(to: a) } else { p.addLine(to: a) }; q.addEllipse(in: CGRect(x: a.x - r, y: a.y - r, width: r * 2, height: r * 2)) } }
            q.addEllipse(in: CGRect(x: dot.x - 2, y: dot.y - 2, width: 4, height: 4))
            lines.path = p; lines.fillColor = nil; lines.strokeColor = NSColor(white: 1, alpha: 0.35).cgColor; lines.lineWidth = 1
            dots.path = q; dots.fillColor = NSColor.white.cgColor; dots.shadowColor = NSColor.white.cgColor; dots.shadowRadius = 3; dots.shadowOpacity = 0.8; dots.shadowOffset = .zero
            l.addSublayer(lines); l.addSublayer(dots); l.name = "stars"
        } else {
            let ink = CAShapeLayer(), p = CGMutablePath()
            p.move(to: CGPoint(x: 6, y: 40)); p.addLine(to: CGPoint(x: 6, y: 6)); p.move(to: CGPoint(x: 6, y: 15)); p.addCurve(to: CGPoint(x: 24, y: 15), control1: CGPoint(x: 8, y: 28), control2: CGPoint(x: 24, y: 29)); p.addLine(to: CGPoint(x: 24, y: 6))
            p.move(to: CGPoint(x: 38, y: 24)); p.addLine(to: CGPoint(x: 38, y: 6)); p.move(to: dot); p.addLine(to: CGPoint(x: dot.x, y: dot.y + 0.1))
            ink.path = p; ink.fillColor = nil; ink.strokeColor = NSColor.white.cgColor; ink.lineWidth = 5.5; ink.lineCap = .round; ink.lineJoin = .round; ink.opacity = 0.95
            ink.shadowColor = NSColor.white.cgColor; ink.shadowRadius = 3; ink.shadowOpacity = 0.9; ink.shadowOffset = .zero
            l.addSublayer(ink)
        }
        return l
    }

    // MARK: Real days

    /// A small touch on the day itself. Calm colors that belong to nobody.
    private func show(_ m: Moment) {
        func say(_ l: CALayer, _ body: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1)) { found.append(Found(layer: l, body: body, line: m.line, link: m.link)) }
        let colors = [0xFFC94D, 0x57C7A5, 0xF7F1E6, 0x8FB4F2].map(Look.color)
        /// The edge of a roof that faces you, or the way from lamp to lamp in front while there is no such building.
        func edge(_ names: [String: (x: CGFloat, y: CGFloat, z: CGFloat)]) -> (way: [CGPoint], z: CGFloat, on: CALayer?) {
            if let b = buildings.last(where: { names[Self.plain($0.name)] != nil }), let n = names[Self.plain(b.name)] {
                let k = b.scale
                return ([(-n.x, -n.y), (n.x, -n.y), (n.x, n.y)].map { Self.flat(b.spot.x + $0.0 * k, b.spot.y + $0.1 * k, n.z * k) }, b.layer.zPosition + 0.05, b.layer)
            }
            return ([(-2.2, -2.2), (2.2, -2.2)].map { Self.flat($0.0, $0.1, 0.62) }, 620, nil)
        }
        func sagging(_ way: [CGPoint], _ sag: CGFloat) -> [CGPoint] {
            zip(way, way.dropFirst()).flatMap { a, b in (0..<12).map { i in let t = CGFloat(i) / 12; return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t - sag * 4 * t * (1 - t)) } } + [way.last!]
        }
        /// A layer just big enough to be tapped, with everything drawn on it.
        func board(_ points: [CGPoint], _ z: CGFloat) -> (CALayer, CGPoint) {
            let xs = points.map(\.x), ys = points.map(\.y), l = CALayer(), o = CGPoint(x: xs.min()! - 6, y: ys.min()! - 12)
            l.frame = CGRect(x: o.x, y: o.y, width: xs.max()! - o.x + 6, height: ys.max()! - o.y + 6); l.zPosition = z
            world.addSublayer(l)
            return (l, o)
        }
        switch m.look {
        case .bunting:
            let e = edge(["hall": (0.74, 0.62, 0.92)]), way = sagging(e.way, e.on == nil ? 9 : 4), (l, o) = board(way, e.z), string = CAShapeLayer(), p = CGMutablePath(), k: CGFloat = e.on == nil ? 1.3 : 1
            for (i, q) in way.enumerated() { let q = CGPoint(x: q.x - o.x, y: q.y - o.y); if i == 0 { p.move(to: q) } else { p.addLine(to: q) } }
            string.path = p; string.fillColor = nil; string.strokeColor = NSColor(white: 1, alpha: 0.9).cgColor; string.lineWidth = 0.9 * k
            l.addSublayer(string)
            for (n, c) in colors.enumerated() {
                let f = CAShapeLayer(), q = CGMutablePath()
                for i in way.indices.dropLast() where i % 2 == 0 && i / 2 % 4 == n {
                    let a = CGPoint(x: way[i].x - o.x, y: way[i].y - o.y), b = CGPoint(x: way[i + 1].x - o.x, y: way[i + 1].y - o.y)
                    q.move(to: a); q.addLine(to: b); q.addLine(to: CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 - 7.5 * k)); q.closeSubpath()
                }
                f.path = q; f.fillColor = (weather.dark ? c.blended(withFraction: 0.35, of: Look.color(0x2A3260))! : c).cgColor
                l.addSublayer(f)
            }
            say(l); e.on.map { say($0, TownArt.extent(buildings.last { $0.layer === e.on }!.name, weather)) }
        case .lights:
            let e = edge(["branch": (0.60, 0.49, 0.80), "bank": (0.80, 0.66, 1.0), "hq": (0.72, 0.70, 0.83)]), way = sagging(e.way, e.on == nil ? 9 : 2.5), (l, o) = board(way, e.z)
            for part in 0..<2 {
                let f = CAShapeLayer(), q = CGMutablePath()
                for i in way.indices where i % 2 == part { let r: CGFloat = 1.7; q.addEllipse(in: CGRect(x: way[i].x - o.x - r, y: way[i].y - o.y - r, width: r * 2, height: r * 2)) }
                f.path = q; f.fillColor = Look.color(part == 0 ? 0xFFE08A : 0xFFF6DC).cgColor
                f.shadowColor = Look.color(0xFFC24D).cgColor; f.shadowOpacity = 1; f.shadowRadius = weather.dark ? 4 : 2; f.shadowOffset = .zero
                l.addSublayer(f)
                move(f, "opacity", part == 0 ? [1, 0.45, 1] : [0.45, 1, 0.45], 3.2)
            }
            say(l); e.on.map { on in say(on, TownArt.extent(buildings.last { $0.layer === on }!.name, weather)) }
        case .banner:
            if blimp == nil {
                let y = land.maxY + 0.6, b = stand("blimp", land.midX, y, 2.9)
                b.zPosition = 700
                world.addSublayer(b)
                move(b, "position", [NSValue(point: Self.flat(land.minX - 9, y, 2.9)), NSValue(point: Self.flat(land.maxX + 9, y, 2.9))], Double(land.width + 18) * 3.6, ahead: 30)
                blimp = b
            }
            guard let blimp else { break }
            // No words on it: words don't move here.
            let w = blimp.bounds.width, flag = CAShapeLayer(), stripe = CAShapeLayer(), rope = CAShapeLayer(), tail = CGPoint(x: w * 0.10, y: w * 0.70)
            func strip(_ shift: CGFloat, _ from: CGFloat, _ to: CGFloat) -> CGPath {
                let p = CGMutablePath(), n = 14
                func at(_ i: Int, _ v: CGFloat) -> CGPoint { let t = CGFloat(i) / CGFloat(n); return CGPoint(x: tail.x - w * (0.12 + 0.62 * t), y: tail.y + w * (0.11 * t + v) + sin(t * 8 + shift) * w * 0.018 * (0.3 + t)) }
                for i in 0...n { if i == 0 { p.move(to: at(i, from)) } else { p.addLine(to: at(i, from)) } }
                for i in (0...n).reversed() { p.addLine(to: at(i, to)) }
                p.closeSubpath(); return p
            }
            for (l, a, b, c) in [(flag, -0.075, 0.075, 0xFFF9EC), (stripe, -0.018, 0.018, 0xFFC94D)] as [(CAShapeLayer, CGFloat, CGFloat, Int)] {
                l.path = strip(0, a, b); l.fillColor = (weather.dark ? Look.color(c).blended(withFraction: 0.35, of: Look.color(0x2A3260))! : Look.color(c)).cgColor
                move(l, "path", [0, .pi * 0.67, .pi * 1.33, .pi * 2].map { strip(-$0, a, b) }, 2.4, straight: true)
            }
            let p = CGMutablePath(); p.move(to: tail); p.addLine(to: CGPoint(x: tail.x - w * 0.12, y: tail.y + w * 0.06)); p.move(to: tail); p.addLine(to: CGPoint(x: tail.x - w * 0.12, y: tail.y - w * 0.06))
            rope.path = p; rope.strokeColor = NSColor(white: 1, alpha: 0.9).cgColor; rope.lineWidth = 1
            [rope, flag, stripe].forEach(blimp.addSublayer)
            say(blimp, CGRect(x: -0.65, y: 0.4, width: 1.6, height: 0.55))
        }
    }
}

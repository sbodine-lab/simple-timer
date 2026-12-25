import AppKit
import Metal

/// Pictures of the town without a window: a still one, or one of the real moving layers a few seconds in, particles and all.
func townPicture(_ path: String, live: Bool = false, seconds: Double = 0, steps: Int = 30, _ make: () -> TownScene) {
    let k: CGFloat = 2, space = CGColorSpace(name: CGColorSpace.sRGB)!, was = Stage.moves
    Stage.moves = live
    defer { Stage.moves = was }
    // Movements only stay on layers that are in a tree when they are handed over.
    CATransaction.begin(); CATransaction.setDisableActions(true)
    let v = make(), w = Int(v.bounds.width * k), h = Int(v.bounds.height * k)
    let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
    var picture: CGImage?
    if live, let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]; d.storageMode = .shared
        let t = device.makeTexture(descriptor: d)!, r = CARenderer(mtlTexture: t, options: [kCARendererColorSpace: space, kCARendererMetalCommandQueue: queue]), host = CALayer()
        host.bounds = CGRect(x: 0, y: 0, width: w, height: h); host.anchorPoint = .zero; host.sublayerTransform = CATransform3DMakeScale(k, k, 1)
        v.layer!.removeFromSuperlayer(); v.layer!.anchorPoint = .zero; v.layer!.position = .zero
        host.addSublayer(v.layer!)
        r.layer = host; r.bounds = host.bounds
        CATransaction.commit(); CATransaction.flush()
        let start = CACurrentMediaTime()
        for i in 0...steps { // particles are worked out frame by frame
            r.beginFrame(atTime: start + 0.05 + Double(i) * (steps > 30 ? seconds / Double(steps) : 0.05 + seconds / 30), timeStamp: nil)
            r.addUpdate(r.bounds); r.render(); r.endFrame()
        }
        let b = queue.makeCommandBuffer()!; b.commit(); b.waitUntilCompleted()
        t.getBytes(c.data!, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        let up = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: c.bitmapInfo.rawValue)!
        up.translateBy(x: 0, y: CGFloat(h)); up.scaleBy(x: 1, y: -1)
        up.draw(c.makeImage()!, in: CGRect(x: 0, y: 0, width: w, height: h))
        picture = up.makeImage()
    } else {
        CATransaction.commit()
        v.layoutSubtreeIfNeeded(); v.displayIfNeeded(); CATransaction.flush()
        c.scaleBy(x: k, y: k)
        v.layer!.render(in: c)
        picture = c.makeImage()
    }
    try! NSBitmapImageRep(cgImage: picture!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

/// A town with this many buildings, the same one every time.
func someTown(_ n: Int) -> [TownScene.Thing] {
    (0..<n).map { i in let icon = ["bank", "school", "home", "tower", "hall", "lighthouse", "shop", "cabin", "balloon", "wheel", "castle"][i % 11]
        return (icon, i % 4 == 0, i % 11 > 7 ? nil : Session(at: Date(timeIntervalSince1970: Double(i) * 1777), seconds: Double(600 + i * 97), label: "School", icon: icon)) }
}
/// Noon, morning, evening or night on a day.
func someDay(_ y: Int, _ m: Int, _ d: Int, _ light: String = "day") -> Date {
    Calendar.current.date(from: DateComponents(year: y, month: m, day: d, hour: ["day": 12, "dawn": 7, "dusk": 18, "night": 22][light]!))!
}

/// `worlds DIR` draws every world at every time of day, everyone who visits and every small thing. `only` picks one part.
func worlds(_ folder: String, only: String? = nil) {
    let size = NSSize(width: 416, height: 420), lights = ["day", "dawn", "dusk", "night"]
    func draw(_ name: String, _ w: Weather, _ n: Int = 23, best: Int? = nil, glad: Bool = false, live: Bool = false, seconds: Double = 0, height: CGFloat = 420, air: Bool = true, _ v: Visitors = .none) {
        townPicture("\(folder)/\(name).png", live: live, seconds: seconds) {
            let t = TownScene(someTown(n), best: best ?? 41, size: NSSize(width: size.width, height: height), weather: w, pip: Pip.picture(.happy, w.festive ? ["santa"] : []), rising: nil, glad: glad, visitors: v)
            if !air { t.layer!.sublayers![2].removeFromSuperlayer() } // the sky, the island, the air, the frame
            return t
        }
    }
    func want(_ s: String) -> Bool { only == s || only == nil && !["before", "places"].contains(s) } // those two are for comparing and measuring
    /// The first day of a month that is dry, or wet, in this world.
    func day(_ w: World, _ light: String, wet: Bool = false) -> Weather {
        let m = World.allCases.firstIndex(of: w)! + 1
        let kind: Weather.Light = ["day": .day, "dawn": .dawn, "dusk": .dusk, "night": .night][light]!
        for d in 5...28 { for h in [12, 22, 5, 6, 7, 8, 16, 17, 18, 19, 20, 21] {
            let x = Weather(Calendar.current.date(from: DateComponents(year: 2027, month: m, day: d, hour: h, minute: 30))!, world: w)
            if x.rain == wet, x.light == kind { return x }
        } }
        fatalError("no such day in \(w) at \(light)")
    }
    if want("before") { // the same pictures as before there were worlds
        for (name, h) in [("day", 12), ("dawn", 8), ("dusk", 17), ("night", 21)] {
            let d = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: h))!
            draw("christmas-\(name)", Weather(d, holiday: .christmas, world: .christmas), air: false); draw("christmas-\(name)-live", Weather(d, holiday: .christmas, world: .christmas), live: true)
        }
        for n in [0, 3, 90, 300] { draw("plain-\(n)", Weather(someDay(2026, 7, 14)), n, best: n) }
    }
    if want("all") { for w in World.allCases where w != .christmas { for l in lights { draw("world-\(w.rawValue)-\(l)", day(w, l), live: true, seconds: 6) } } }
    if want("rest") {
        for w in World.allCases { let l = w == .christmas ? Holiday.christmas : nil; draw("still-\(w.rawValue)", { var x = day(w, "day"); x.holiday = l; return x }()); draw("few-\(w.rawValue)", day(w, "day"), 2, best: 2, live: true); draw("many-\(w.rawValue)", day(w, "day"), 300, best: 300, live: true) }
        for w in [World.puddles, .bloom, .railway] { for l in ["day", "night"] { draw("rain-\(w.rawValue)-\(l)", day(w, l, wet: true), live: true, seconds: 0) } }
        for (m, d) in (5...28).map({ (3, $0) }) { let x = Weather(someDay(2027, m, d), world: .puddles); if x.bow { draw("bow-puddles", x, live: true); draw("bow-puddles-glad", x, glad: true, live: true); break } }
        draw("glad-lights", day(.lights, "night"), glad: true, live: true); draw("glad-moon", day(.moon, "day"), glad: true, live: true)
        for (h, m, d) in [(Holiday.halloween, 10, 31), (.harvest, 11, 26), (.easter, 3, 28), (.valentine, 2, 14), (.lunar, 2, 6), (.july, 7, 4)] { for l in ["day", "night"] { let t = someDay(2027, m, d, l); draw("holiday-\(h)-\(l)", Weather(t, holiday: h, world: World.on(t)), live: true, seconds: 3) } }
        // Fireworks burst in a blink, so these are worked out as finely as on a screen.
        for i in 0..<3 { let t = someDay(2027, 7, 4, "night"); townPicture("\(folder)/fireworks-\(i).png", live: true, seconds: 4.4 + Double(i) * 0.5, steps: 300) { TownScene(someTown(23), best: 41, size: size, weather: Weather(t, holiday: .july, world: .camp), pip: nil, rising: nil) } }
        draw("holiday-christmas-beach", Weather(someDay(2026, 12, 20), holiday: .christmas, world: .beach), live: true, seconds: 3)
    }
    if want("guests") {
        for (i, g) in Guest.all.enumerated() {
            let w = [World.bloom, .beach, .orchard, .puddles, .camp][i % 5], stay = Visitors.Stay(guest: g, line: ""), other = Visitors.Stay(guest: Guest.all[(i + 7) % 26], line: "")
            draw("guest-\(g.id)", day(w, "day"), live: true, seconds: 1, Visitors(guests: [stay]))
            // By night in a small town and in a large one, and by day in a large one, each in another world.
            draw("guest-\(g.id)-night", day([World.railway, .orchard, .christmas, .sweets, .mushroom][i % 5], "night"), 4, best: 4, live: true, seconds: 1, Visitors(guests: [stay]))
            draw("guest-\(g.id)-large", day([World.clouds, .moon, .lights, .bloom, .railway][i % 5], "day"), 150, live: true, seconds: 1, Visitors(guests: [stay]))
            draw("guest-\(g.id)-large-night", day([World.beach, .lights, .clouds, .camp, .moon][i % 5], "night"), 90, live: true, seconds: 1, Visitors(guests: [stay]))
            draw("guest-\(g.id)-two", day([World.moon, .clouds, .railway, .lights][i % 4], ["day", "night"][i % 2]), [2, 23, 90][i % 3], live: true, seconds: 5, Visitors(guests: [stay, other]))
        }
    }
    if want("places") { covers() }
    if want("small") {
        for d in Daily.all {
            let l = d.when == .night ? "night" : "day", v = Visitors(small: d, wearing: ["bow"])
            draw("small-\(d.id)", day(.orchard, l), live: true, seconds: 3, v)
            draw("small-\(d.id)-night", day(.beach, l == "day" && d.when == .always ? "night" : l), 5, best: 5, live: true, seconds: 9, v)
            draw("small-\(d.id)-moon", day(.moon, "day"), [0, 23, 120][Daily.all.firstIndex(of: d)! % 3], live: true, seconds: 3, v)
            draw("small-\(d.id)-crowd", day(.bloom, l), 12, best: 12, live: true, seconds: 3, Visitors(guests: ["teapot", "coaster"].map { id in .init(guest: Guest.all.first { $0.id == id }!, line: "") }, small: d))
            draw("small-\(d.id)-still", day(.railway, l), 60, v)
        }
    }
    if want("moments") {
        for (i, look) in [Moment.Look.bunting, .lights, .banner].enumerated() {
            let v = Visitors(moment: Moment(id: "x", topic: .business, date: Date(), line: "One line.", link: URL(string: "https://www.example.com/a")!, look: look))
            draw("moment-\(i)", day(.orchard, "day"), live: true, seconds: 3, v); draw("moment-\(i)-night", day(.sweets, "night"), live: true, seconds: 3, v); draw("moment-\(i)-new", day(.camp, "day"), 1, best: 1, live: true, seconds: 3, v)
        }
    }
}

/// Whether anyone who visits stands in front of a building or the world's own big thing, or hangs out of the picture, in towns of every size.
/// It counts the points of the real pictures, and those who cross along the shore are tried all the way.
func covers() {
    let size = NSSize(width: 416, height: 420), w = Int(size.width), h = Int(size.height), was = Stage.moves
    Stage.moves = false
    defer { Stage.moves = was }
    /// What this layer covers when it is this much further along.
    func mask(_ l: CALayer, _ f: Found, _ t: TownScene, by d: CGPoint = .zero) -> [UInt8] {
        var p = [UInt8](repeating: 0, count: w * h)
        guard let i = l.contents, CFGetTypeID(i as CFTypeRef) == CGImage.typeID else { return p }
        let c = CGContext(data: &p, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)!
        c.draw(i as! CGImage, in: t.frame(of: Found(layer: l)).offsetBy(dx: d.x, dy: d.y))
        return p
    }
    var worst: [String: [String]] = [:]
    for (gi, g) in Guest.all.enumerated() { for n in [2, 11, 23, 90, 300] { for world in World.allCases { autoreleasepool {
        let m = World.allCases.firstIndex(of: world)! + 1, pal = Guest.all.first { $0.place == .sky && $0 != g }!
        for second in [false, true] {
            let a = Visitors.Stay(guest: g, line: "here"), b = Visitors.Stay(guest: pal, line: "")
            let t = TownScene(someTown(n), best: 41, size: size, weather: Weather(someDay(2027, m, 15), holiday: world == .christmas ? .christmas : nil, world: world), pip: nil, rising: nil, visitors: Visitors(guests: second ? [b, a] : [a]))
            guard let f = t.found.first(where: { $0.line == "here" }) else { check(false, true, "\(g.id) is there in \(world)"); continue }
            let crosses = ["pirate", "turtle", "serpent"].contains(g.id) && !second && world.sea, r = t.frame(of: f)
            let steps = crosses ? stride(from: -r.maxX, through: size.width - r.minX, by: 16).map { CGPoint(x: $0, y: -$0 * 0.227 / 0.866) } : [.zero]
            var over: (part: Double, what: String) = (0, "")
            for d in steps {
                let mine = mask(f.layer, f, t, by: d), here = r.offsetBy(dx: d.x, dy: d.y), z = f.layer.superlayer!.zPosition
                for (l, name) in t.buildings.map({ ($0.layer, $0.name) }) + (t.landmark.map { [($0.layer, "the " + $0.name)] } ?? []) where l.zPosition < z {
                    let whole = Found(layer: l, body: TownArt.extent(name.replacingOccurrences(of: "the ", with: ""), t.weather))
                    guard t.frame(of: whole).intersects(here) else { continue }
                    let its = mask(l, whole, t); var all = 0, hid = 0
                    for k in 0..<(w * h) where its[k] > 128 { all += 1; if mine[k] > 128 { hid += 1 } }
                    let part = Double(hid) / Double(max(1, all))
                    if part > over.part { over = (part, name) }
                }
            }
            let out = crosses || ["pipballoon", "skywhale", "biplane", "koi", "liner"].contains(g.id) ? 0 : 1 - Double(r.intersection(CGRect(origin: .zero, size: size)).width * r.intersection(CGRect(origin: .zero, size: size)).height / (r.width * r.height))
            if over.part > 0.12 || out > 0.03 { worst["\(String(format: "%02d", gi)) \(g.id) \(second ? "second" : "first")", default: []].append("\(world.rawValue)/\(n)" + (over.part > 0.12 ? " hides \(Int(over.part * 100))% of \(over.what)" : "") + (out > 0.03 ? " out \(Int(out * 100))%" : "")) }
        }
    } } } }
    for (k, v) in worst.sorted(by: { $0.key < $1.key }) { print(k + ":", v.count, "of 60:", v.prefix(9).joined(separator: ", ")) }
    print(worst.isEmpty ? "Nobody is in the way." : "\(worst.count) in the way")
}

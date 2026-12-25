import AppKit

/// The pictures the town is made of, from Art/make-town.py.
enum TownArt {
    private static let folder: URL = {
        let inApp = Bundle.main.resourceURL?.appendingPathComponent("town")
        if let inApp, FileManager.default.fileExists(atPath: inApp.path) { return inApp }
        return URL(fileURLWithPath: "Art/town")
    }()
    private static var ready: [String: CGImage] = [:], tops: [String: CGRect] = [:]
    private static let lock = NSLock()

    /// How many units wide a picture is, and how high above the ground its middle sits. The same numbers as in make-town.py, town-worlds.py and town-guests.py.
    static func span(_ name: String) -> CGFloat {
        if let g = guests[name] { return g.span }
        if name.hasSuffix("-l"), let s = grand[String(name.dropLast(2))] { return s }
        let name = name.hasSuffix("-b") || name.hasSuffix("-c") ? String(name.dropLast(2)) : name // the same thing in another color
        if name.hasPrefix("ground") { return 7.8 }
        if low(name) { return 1.2 }
        if name.hasPrefix("oak") || ["pine", "litpine", "lamp", "lolly", "gumdrop", "cane", "penguin", "tulips", "puff", "moonrock", "crystal", "appletree", "shroom", "hedgehog", "earth"].contains(name) { return 1.9 }
        if name.hasPrefix("villa") || name.hasPrefix("aerostat") || ["site", "bigtree", "gingerbread", "bigduck", "cherry", "dome", "bigshroom", "station"].contains(name) { return 3.6 }
        return ["hq": 5.4, "campus": 4.2, "sleigh": 4.6, "palm": 2.6][name] ?? 3.1
    }
    /// The grand ones need more room above them.
    private static let grand: [String: CGFloat] = ["tower": 5, "shop": 3.6, "cabin": 3.6, "library": 3.6, "lab": 3.6, "studio": 4.2, "gym": 3.8, "lighthouse": 4.6, "hall": 4.4, "castle": 4.4, "wheel": 4.4, "balloon": 4.6,
                                                   "cafe": 4.8, "greenhouse": 3.6, "hospital": 4.4, "courthouse": 4.4, "theater": 4, "stadium": 3.6, "workshop": 4.4]
    static func middle(_ name: String) -> CGFloat { guests[name]?.middle ?? (low(name) ? 0.15 : name.hasPrefix("aerostat") ? 1.25 : 0.82) }
    /// Things on wheels, which come four times, a quarter turn to the left each.
    private static func low(_ name: String) -> Bool { ["car", "taxi", "rover", "loco", "wagon"].contains { name.hasPrefix($0) && name.dropFirst($0.count).allSatisfy(\.isNumber) } }
    /// Parts that move share the numbers of their guest, so they can be laid right over each other.
    private static let guests: [String: (span: CGFloat, middle: CGFloat)] = {
        let sizes: [String: (CGFloat, CGFloat)] = ["snowglobe": (3.1, 1.05), "pipballoon": (3.4, 0.62), "narwhal": (4.0, 0.45), "teapot": (3.6, 0.9), "skywhale": (4.1, 0.85), "dino": (3.4, 1.0), "pirate": (3.9, 1.2), "biplane": (3.4, 0.82),
            "bigcat": (3.2, 0.5), "sub": (3.4, 0.7), "ufo": (3.4, 0.82), "llamas": (3.5, 0.95), "turtle": (3.6, 0.75), "koi": (3.8, 0.82), "circus": (3.4, 0.92), "liner": (4.6, 0.7), "icecream": (3.6, 1.05), "dragon": (3.4, 0.95), "elephant": (3.1, 0.95),
            "flamingo": (3.2, 0.75), "coaster": (3.8, 0.8), "serpent": (4.2, 0.85), "giantbot": (3.6, 1.3), "chess": (3.7, 0.42), "noodles": (3.8, 1.4), "bookbus": (3.6, 0.95)]
        var all: [String: (span: CGFloat, middle: CGFloat)] = [:]
        for (id, s) in sizes { for part in [""] + (Guest.parts[id] ?? []).map({ "-" + $0 }) { all["guest-" + id + part] = s } }
        all["guest-coaster-car"] = (1.2, 0.15)
        return all
    }()

    /// Where the foot of a car is at even moments of one lap, right of and above the foot of the coaster. From Art/town-guests.py.
    static let coasterWay: [(CGFloat, CGFloat)] = [
        (-1.40, 0.39), (-1.37, 0.61), (-1.33, 0.80), (-1.31, 0.97), (-1.26, 1.11), (-1.20, 1.25), (-1.14, 1.38), (-1.08, 1.50), (-1.01, 1.60), (-0.86, 1.70), (-0.66, 1.65), (-0.56, 1.55),
        (-0.49, 1.44), (-0.42, 1.32), (-0.36, 1.17), (-0.32, 1.01), (-0.28, 0.84), (-0.22, 0.69), (-0.14, 0.53), (-0.03, 0.38), (0.10, 0.27), (0.27, 0.23), (0.49, 0.24), (0.70, 0.27),
        (0.90, 0.32), (1.02, 0.39), (1.07, 0.51), (1.07, 0.64), (1.01, 0.77), (0.93, 0.85), (0.81, 0.91), (0.68, 0.93), (0.55, 0.92), (0.43, 0.86), (0.32, 0.78), (0.25, 0.66),
        (0.22, 0.52), (0.23, 0.37), (0.31, 0.25), (0.46, 0.18), (0.67, 0.13), (0.90, 0.09), (1.08, 0.08), (1.30, 0.09), (1.34, 0.02), (1.15, -0.03), (0.92, -0.04), (0.69, -0.04),
        (0.46, -0.04), (0.24, -0.03), (0.01, -0.02), (-0.22, -0.01), (-0.44, 0.01), (-0.67, 0.03), (-0.89, 0.05), (-1.09, 0.10), (-1.25, 0.17), (-1.40, 0.24), (-1.48, 0.28), (-1.43, 0.33),
    ]

    /// Nil when there is no such picture yet, and whoever asks leaves the thing out.
    static func image(_ name: String, _ w: Weather) -> CGImage? {
        let kind = name + (w.snow || w.dark ? "~" : "") + (w.snow ? "s" : "") + (w.dark ? "n" : ""), pink = w.pink && w.dark, key = kind + (pink ? "+" : "")
        lock.lock(); let have = ready[key], none = missing.contains(key); lock.unlock()
        if let have { return have }
        if none { return nil }
        for file in [kind] + (w.dark ? [name + "~n"] : []) + (w.snow ? [name + "~s"] : []) + [name] + (w.snow ? [] : (w.dark ? [name + "~sn"] : []) + [name + "~s"]) { // some only come in the snow
            for type in ["heic", "png"] {
                guard let i = load(folder.appendingPathComponent("\(file).\(type)")) else { continue }
                let i2 = pink && file.hasSuffix("n") ? rosy(i) : i
                lock.lock(); ready[key] = i2; lock.unlock()
                return i2
            }
        }
        // A new building that has only been drawn for the page yet.
        if Game.buildings.contains(where: { $0.icon == name }), let i = load(icons.appendingPathComponent(name + ".png")) { lock.lock(); ready[key] = i; lock.unlock(); return i }
        lock.lock(); missing.insert(key); lock.unlock()
        return nil
    }
    private static var missing: Set<String> = []
    private static let icons: URL = {
        let inApp = Bundle.main.resourceURL?.appendingPathComponent("icons")
        if let inApp, FileManager.default.fileExists(atPath: inApp.path) { return inApp }
        return URL(fileURLWithPath: "Art/icons")
    }()
    private static func load(_ url: URL) -> CGImage? {
        CGImageSourceCreateWithURL(url as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) }
    }
    /// The lit windows and lamps of a night picture in pink, and everything else left as it is.
    private static func rosy(_ i: CGImage) -> CGImage {
        let w = i.width, h = i.height
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return i }
        c.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h))
        let p = c.data!.assumingMemoryBound(to: UInt8.self)
        for at in stride(from: 0, to: w * h * 4, by: 4) {
            let r = Int(p[at]), g = Int(p[at + 1]), b = Int(p[at + 2])
            guard r > 170, g > 120, r - b > 22 else { continue } // bright and warm
            let k = min(256, (r - b - 22) * 8)
            p[at + 1] = UInt8(g + (r * 56 / 100 - g) * k / 256); p[at + 2] = UInt8(b + (r * 80 / 100 - b) * k / 256)
        }
        return c.makeImage() ?? i
    }
    /// Small, cut to its edges, for a menu.
    static func icon(_ name: String, _ w: Weather) -> NSImage? {
        guard let i = image(name, w) else { return nil }
        let e = extent(name, w), W = CGFloat(i.width), H = CGFloat(i.height), side = max(e.width * W, e.height * H)
        guard let cut = i.cropping(to: CGRect(x: e.minX * W, y: (1 - e.maxY) * H, width: e.width * W, height: e.height * H)) else { return nil }
        let size = NSSize(width: 18, height: 18), k = 18 / side
        return NSImage(size: size, flipped: false) { r in
            let s = NSSize(width: CGFloat(cut.width) * k, height: CGFloat(cut.height) * k)
            NSImage(cgImage: cut, size: s).draw(in: NSRect(x: (r.width - s.width) / 2, y: (r.height - s.height) / 2, width: s.width, height: s.height), alpha: 1)
            return true
        }
    }
    /// Has everything on hand before the tab is opened, without holding anything up.
    static func warm(_ names: Set<String>, _ w: Weather) { DispatchQueue.global(qos: .utility).async { for n in names { _ = image(n, w) } } }
    static func forget() { lock.lock(); ready = [:]; missing = []; lock.unlock() }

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
    /// The highest spot of a picture, as parts of its size.
    static func peak(_ name: String, _ w: Weather) -> CGPoint {
        if let p = peaks[name] { return p }
        guard let i = image(name, w) else { return CGPoint(x: 0.5, y: 0.8) }
        let n = 128
        var a = [UInt8](repeating: 0, count: n * n)
        CGContext(data: &a, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)?
            .draw(i, in: CGRect(x: 0, y: 0, width: n, height: n))
        for y in 0..<n {
            let on = (0..<n).filter { a[y * n + $0] > 90 }
            guard on.count > 1 else { continue }
            let p = CGPoint(x: (CGFloat(on.first! + on.last!) / 2 + 0.5) / CGFloat(n), y: 1 - CGFloat(y) / CGFloat(n))
            peaks[name] = p
            return p
        }
        return CGPoint(x: 0.5, y: 0.8)
    }
    private static var peaks: [String: CGPoint] = [:]
    /// The color of one spot, so what is drawn in code matches what was made in 3D.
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

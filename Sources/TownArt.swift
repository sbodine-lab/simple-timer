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

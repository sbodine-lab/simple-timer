import AppKit

/// The app's own little 3D icons, made by Art/make-icons.py. All share one camera, so a building
/// drawn in the same square as the "plot" tile stands on it.
enum Icon {
    /// Tests run outside the app, next to the Art folder.
    private static let folder: URL = {
        let inApp = Bundle.main.resourceURL?.appendingPathComponent("icons")
        if let inApp, FileManager.default.fileExists(atPath: inApp.path) { return inApp }
        return URL(fileURLWithPath: "Art/icons")
    }()
    private static var whole: [String: NSImage] = [:], tight: [String: NSImage] = [:]

    /// The full square, for standing things on a plot.
    static func image(_ name: String) -> NSImage {
        if let i = whole[name] { return i }
        let i = NSImage(contentsOf: folder.appendingPathComponent(name + ".png")) ?? NSImage(size: NSSize(width: 1, height: 1))
        whole[name] = i
        return i
    }

    /// Cut to its edges, for use as a small icon.
    static func small(_ name: String) -> NSImage {
        if let i = tight[name] { return i }
        let full = image(name)
        guard let cg = full.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return full }
        let w = cg.width, h = cg.height
        var alpha = [UInt8](repeating: 0, count: w * h)
        CGContext(data: &alpha, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(),
                  bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)?.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var box = CGRect.null
        for y in 0..<h { for x in 0..<w where alpha[y * w + x] > 40 { box = box.union(CGRect(x: x, y: y, width: 1, height: 1)) } }
        let side = max(box.width, box.height)
        let square = NSImage(size: NSSize(width: side, height: side))
        if let cut = cg.cropping(to: box) {
            square.lockFocus()
            NSImage(cgImage: cut, size: box.size).draw(in: NSRect(x: (side - box.width) / 2, y: (side - box.height) / 2, width: box.width, height: box.height))
            square.unlockFocus()
        }
        tight[name] = square
        return square
    }

    private static var ready: [String: NSImage] = [:]
    /// The same picture already brought down to the size it is shown at, so a page full of them draws at once.
    static func at(_ side: CGFloat, _ name: String, small cut: Bool = false) -> NSImage { fit(side, name + (cut ? "/" : "")) { cut ? small(name) : image(name) } }
    static func fit(_ side: CGFloat, _ key: String, _ make: () -> NSImage) -> NSImage {
        let dots = max(1, Int((side * 2).rounded(.up))), key = "\(dots) " + key
        if let i = ready[key] { return i }
        let full = make()
        guard full.size.width > 1, let c = CGContext(data: nil, width: dots, height: dots, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return full }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
        full.draw(in: NSRect(x: 0, y: 0, width: dots, height: dots), alpha: 1)
        NSGraphicsContext.restoreGraphicsState()
        let i = NSImage(cgImage: c.makeImage()!, size: NSSize(width: side, height: side))
        if ready.count > 160 { ready.removeAll() } // a growing town changes size now and then
        ready[key] = i
        return i
    }

    // Pip is put together from many pictures, and few of them are on screen at a time. So these are read at the size
    // they are shown at, and forgotten again when there are many.
    private static let cuts: NSCache<NSString, CGImage> = { let c = NSCache<NSString, CGImage>(); c.totalCostLimit = 48 << 20; return c }()
    /// Pictures on top of each other, `dots` pixels wide. Works from any thread. Nil when one of them alone is missing.
    static func cut(_ names: [String], _ dots: Int) -> CGImage? {
        let key = "\(dots) \(names.joined(separator: "+"))" as NSString
        if let i = cuts.object(forKey: key) { return i }
        guard dots > 0, let c = CGContext(data: nil, width: dots, height: dots, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        c.interpolationQuality = .high
        var any = false
        for n in names {
            guard let i = read(n, dots) else { continue }
            c.draw(i, in: CGRect(x: 0, y: 0, width: dots, height: dots)); any = true
        }
        guard any, let i = c.makeImage() else { return nil }
        cuts.setObject(i, forKey: key, cost: dots * dots * 4)
        return i
    }
    /// The same cut to its edges, for a small picture of one thing.
    static func thumb(_ names: [String], _ dots: Int) -> CGImage? {
        if let i = ready(names, dots) { return i }
        guard let full = cut(names, 320) else { return nil }
        let n = full.width
        var alpha = [UInt8](repeating: 0, count: n * n)
        CGContext(data: &alpha, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n, space: CGColorSpaceCreateDeviceGray(),
                  bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)?.draw(full, in: CGRect(x: 0, y: 0, width: n, height: n))
        var (x0, x1, y0, y1) = (n, -1, n, -1)
        for y in 0..<n { for x in 0..<n where alpha[y * n + x] > 40 { x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } }
        guard x1 >= x0, let part = full.cropping(to: CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1)),
              let c = CGContext(data: nil, width: dots, height: dots, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let k = CGFloat(dots) / CGFloat(max(part.width, part.height)), w = CGFloat(part.width) * k, h = CGFloat(part.height) * k
        c.interpolationQuality = .high
        c.draw(part, in: CGRect(x: (CGFloat(dots) - w) / 2, y: (CGFloat(dots) - h) / 2, width: w, height: h))
        guard let i = c.makeImage() else { return nil }
        cuts.setObject(i, forKey: name(names, dots), cost: dots * dots * 4)
        return i
    }
    private static var found: [String: Bool] = [:]
    /// Whether there is such a picture at all.
    static func has(_ name: String) -> Bool {
        if let f = found[name] { return f }
        let f = FileManager.default.fileExists(atPath: folder.appendingPathComponent(name + ".png").path)
        found[name] = f
        return f
    }
    private static func name(_ names: [String], _ dots: Int) -> NSString { "small \(dots) \(names.joined(separator: "+"))" as NSString }
    /// Only if it is there already.
    static func ready(_ names: [String], _ dots: Int) -> CGImage? { cuts.object(forKey: name(names, dots)) }
    private static func read(_ name: String, _ dots: Int) -> CGImage? {
        if name == "eyes-wink" { return wink(dots) }
        let how = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: dots, kCGImageSourceShouldCacheImmediately: true] as CFDictionary
        return CGImageSourceCreateWithURL(folder.appendingPathComponent(name + ".png") as CFURL, nil).flatMap { CGImageSourceCreateThumbnailAtIndex($0, 0, how) }
    }
    /// One eye open and one shut, from the pictures of both.
    private static func wink(_ dots: Int) -> CGImage? {
        guard let open = read("eyes-happy", dots), let shut = read("eyes-cheer", dots),
              let c = CGContext(data: nil, width: dots, height: dots, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let all = CGRect(x: 0, y: 0, width: dots, height: dots), (left, right) = all.divided(atDistance: CGFloat(dots) / 2, from: .minXEdge)
        for (i, half) in [(open, left), (shut, right)] { c.saveGState(); c.clip(to: half); c.draw(i, in: all); c.restoreGState() }
        return c.makeImage()
    }

    static func menu(_ name: String) -> NSImage {
        let i = small(name).copy() as! NSImage
        i.size = NSSize(width: 18, height: 18)
        return i
    }
}

extension NSImage {
    func draw(in r: NSRect, alpha: CGFloat) {
        NSGraphicsContext.current?.imageInterpolation = .high
        draw(in: r, from: .zero, operation: .sourceOver, fraction: alpha, respectFlipped: true, hints: nil)
    }
}

/// A light tap you can feel on the trackpad.
func tick() { NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now) }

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

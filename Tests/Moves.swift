import AppKit

/// Pip's moves as strips of pictures, frame by frame, from the very animations the app plays.
func moves(_ folder: String) {
    Stage.moves = true
    let side: CGFloat = 120, cell = NSSize(width: 176, height: 170), k: CGFloat = 2
    func strip(_ name: String, _ wearing: [String], _ mood: Mood = .happy, frames: Int, seconds: Double, of key: String, _ go: (PipView) -> Void) {
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: cell), styleMask: .borderless, backing: .buffered, defer: false)
        let host = NSView(frame: NSRect(origin: .zero, size: cell)), p = PipView(mood, wearing, side: side) {}
        w.contentView = host; host.wantsLayer = true; host.addSubview(p)
        p.setFrameOrigin(NSPoint(x: (cell.width - side) / 2, y: 22))
        host.displayIfNeeded()
        go(p)
        guard let a = p.layer!.animation(forKey: key) as? CAKeyframeAnimation, let values = a.values as? [CATransform3D] else { print("FAIL no \(key) for \(name)"); return }
        p.layer!.removeAllAnimations()
        let ctx = CGContext(data: nil, width: Int(cell.width * k) * frames, height: Int(cell.height * k), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        for i in 0..<frames {
            let t = seconds * Double(i) / Double(frames - 1), n = min(values.count - 1, Int((t / a.duration * Double(values.count - 1)).rounded()))
            CATransaction.begin(); CATransaction.setDisableActions(true); p.layer!.transform = values[n]; CATransaction.commit(); CATransaction.flush()
            ctx.saveGState(); ctx.scaleBy(x: k, y: k); ctx.translateBy(x: cell.width * CGFloat(i), y: 0)
            host.layer!.render(in: ctx)
            ctx.restoreGState()
        }
        try? NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(folder)/move-\(name).png"))
    }
    strip("rock", [], frames: 8, seconds: 1.05, of: "rock") { $0.rock(0.4) }
    strip("turn", ["party"], .cheer, frames: 8, seconds: 0.92, of: "hop") { $0.lap() }
    try? Blocker.html("Instagram", "Whatever you were doing is still here.").write(toFile: "\(folder)/blocked.html", atomically: true, encoding: .utf8)
}

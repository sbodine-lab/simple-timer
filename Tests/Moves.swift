import AppKit

/// Pip's moves as strips of pictures, frame by frame, from the very animations the app plays.
func moves(_ folder: String) {
    Stage.moves = true
    let side: CGFloat = 100, cell = NSSize(width: 150, height: 138), k: CGFloat = 1.5, frames = 12
    /// One strip for each: a name, what he has on, his mood, and what he does.
    typealias Strip = (name: String, wearing: [String], mood: Mood, go: (PipView) -> Void)
    func sheet(_ file: String, _ strips: [Strip], seconds: Double? = nil) {
        let left: CGFloat = 74, ctx = CGContext(data: nil, width: Int((cell.width * CGFloat(frames) + left) * k), height: Int(cell.height * k) * strips.count, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(gray: 0.98, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: ctx.width, height: ctx.height)); ctx.scaleBy(x: k, y: k)
        for (row, s) in strips.enumerated() {
            let w = NSWindow(contentRect: NSRect(origin: .zero, size: cell), styleMask: .borderless, backing: .buffered, defer: false)
            let host = NSView(frame: NSRect(origin: .zero, size: cell)), p = PipView(s.mood, s.wearing, side: side, tall: true) {}
            w.contentView = host; host.wantsLayer = true; host.addSubview(p)
            p.setFrameOrigin(NSPoint(x: (cell.width - side) / 2, y: 12))
            host.displayIfNeeded()
            s.go(p)
            // Everything that moves, with where it is when it doesn't.
            var parts: [(CALayer, CAKeyframeAnimation, Any?)] = []
            for l in [p.ball, p.friend, p.ground!] + (p.ball.sublayers ?? []) {
                for key in l.animationKeys() ?? [] { if let a = l.animation(forKey: key) as? CAKeyframeAnimation, key != "blink" { parts.append((l, a, l.value(forKeyPath: a.keyPath!))) } }
                l.removeAllAnimations()
            }
            let long = parts.map(\.1.duration).max() ?? 0, y = cell.height * CGFloat(strips.count - 1 - row)
            guard long > 0 else { print("FAIL nothing moves for \(s.name)"); continue }
            for i in 0..<frames {
                let t = (seconds ?? long) * Double(i) / Double(frames - 1)
                CATransaction.begin(); CATransaction.setDisableActions(true)
                for (l, a, base) in parts {
                    let v = a.values!, n = min(v.count - 1, Int((t / a.duration * Double(v.count - 1)).rounded()))
                    l.setValue(a.isAdditive ? ((base as! CGFloat) + (v[n] as! CGFloat)) as Any : t >= a.duration ? base : v[n], forKeyPath: a.keyPath!)
                }
                CATransaction.commit(); CATransaction.flush()
                ctx.saveGState(); ctx.translateBy(x: left + cell.width * CGFloat(i), y: y); ctx.clip(to: CGRect(origin: .zero, size: cell))
                host.layer!.render(in: ctx)
                ctx.restoreGState()
            }
            NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
            NSAttributedString(string: "\(s.name)\n\(String(format: "%.2f", long)) s", attributes: [.font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.darkGray]).draw(at: NSPoint(x: 8, y: y + 50))
            NSGraphicsContext.restoreGraphicsState()
        }
        try? NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(folder)/\(file).png"))
    }
    let on = [["party", "duck"], ["cape", "bow"], ["tophat", "cat"], ["cowboy", "scarf"], ["wings", "balloon"], ["robot", "beanie"], ["glasses", "medal"], ["backpack", "wizard"], ["patch", "bandana"], ["viking", "mug"]]
    let all: [Strip] = Move.allCases.enumerated().map { i, m in (m.rawValue, on[i % on.count], .cheer, { $0.finish(.small(m)) }) }
    for i in 0..<4 { sheet("move-\(i + 1)", Array(all[(i * 4)..<(i * 4 + 4)])) }
    sheet("move-5", [("lap", ["party", "duck"], .cheer, { $0.lap() }), ("rock", ["bow"], .happy, { $0.rock(0.4) }), ("hop", ["duck"], .happy, { $0.hop() }), ("toss, bare", [], .happy, { $0.finish(.small(.toss)) })])
    // The same hop by each kind of ball, on one clock.
    let kinds = ["tennis", "basket", "beach", "yarn", "melon", "marble", "eight", "earth", "gold", "disco", "galaxy"]
    sheet("move-6balls", [("Pip", [], .happy, { $0.hop() })] + kinds.map { id in (id, [id], .happy, { $0.hop() }) }, seconds: 0.9)
    opening(folder)
    try? Blocker.html("Instagram", "Whatever you were doing is still here.").write(toFile: "\(folder)/blocked.html", atomically: true, encoding: .utf8)
}

/// The box as it opens, from the same animations, with two things coming out.
private func opening(_ folder: String) {
    let page = NSSize(width: 380, height: 330), k: CGFloat = 0.72, frames = 12, columns = 6, side: CGFloat = 212
    let ctx = CGContext(data: nil, width: Int(page.width * k) * columns, height: Int(page.height * k) * (frames / columns), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setFillColor(CGColor(gray: 0.98, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: ctx.width, height: ctx.height)); ctx.scaleBy(x: k, y: k)
    let w = NSWindow(contentRect: NSRect(origin: .zero, size: page), styleMask: .borderless, backing: .buffered, defer: false)
    let host = NSView(frame: NSRect(origin: .zero, size: page)), box = PresentBox(side: side) {}
    w.contentView = host; host.wantsLayer = true; host.addSubview(box)
    box.translatesAutoresizingMaskIntoConstraints = true
    box.setFrameOrigin(NSPoint(x: 42, y: 30)); host.displayIfNeeded()
    let start = CACurrentMediaTime()
    box.open(["tophat", "duck"].map { Icon.thumb(Gift.of($0)!.pictures(eyes: false), 184) }, to: [NSPoint(x: 95, y: 190), NSPoint(x: 285, y: 190)].map { box.convert($0, from: host) }, size: 92)
    var parts: [(CALayer, CAKeyframeAnimation, Double, Any?)] = []
    func gather(_ l: CALayer) {
        for key in l.animationKeys() ?? [] { if let a = l.animation(forKey: key) as? CAKeyframeAnimation { parts.append((l, a, a.beginTime == 0 ? 0 : max(0, a.beginTime - start), l.value(forKeyPath: a.keyPath!))) } }
        l.removeAllAnimations(); l.sublayers?.forEach(gather)
    }
    gather(box.layer!)
    if parts.isEmpty { print("FAIL the box doesn't open") }
    for i in 0..<frames {
        let t = PresentBox.opening * Double(i) / Double(frames - 1)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for (l, a, late, base) in parts {
            let v = a.values!, x = (t - late) / a.duration
            guard x >= 0, x <= 1 else { l.setValue(base, forKeyPath: a.keyPath!); continue }
            if let times = a.keyTimes, v.count == times.count, let n = (1..<v.count).first(where: { x <= times[$0].doubleValue }), let p = v[n - 1] as? Double, let q = v[n] as? Double {
                let b = times[n - 1].doubleValue, e = times[n].doubleValue
                l.setValue(p + (q - p) * (x - b) / max(e - b, 1e-6), forKeyPath: a.keyPath!)
            } else { l.setValue(v[Int((x * Double(v.count - 1)).rounded())], forKeyPath: a.keyPath!) }
        }
        CATransaction.commit(); CATransaction.flush()
        ctx.saveGState(); ctx.translateBy(x: CGFloat(i % columns) * page.width, y: CGFloat(frames / columns - 1 - i / columns) * page.height); ctx.clip(to: CGRect(origin: .zero, size: page))
        host.layer!.render(in: ctx)
        ctx.restoreGState()
    }
    try? NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(folder)/opening.png"))
}

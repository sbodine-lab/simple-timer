import AppKit

// Draws the pictures on the website from the real app, with a made-up town. Run Art/page/make.sh.
// Nothing of yours is read or changed.

func wait(_ s: Double) { RunLoop.main.run(until: Date(timeIntervalSinceNow: s)) }

func snap(_ w: NSWindow, _ path: String) {
    let v = w.contentView!
    v.wantsLayer = true
    func hideGlass(_ v: NSView) { if v is NSVisualEffectView || v.className.contains("Glass") { v.isHidden = true } else { v.subviews.forEach(hideGlass) } }
    if w.styleMask.contains(.titled) { hideGlass(v) }
    v.layoutSubtreeIfNeeded(); v.displayIfNeeded(); CATransaction.flush()
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(v.bounds.width * 4), pixelsHigh: Int(v.bounds.height * 4), bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = v.bounds.size
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = ctx
    w.effectiveAppearance.performAsCurrentDrawingAppearance {
        w.backgroundColor.setFill(); v.bounds.fill()
        if v.isFlipped { ctx.cgContext.translateBy(x: 0, y: v.bounds.height); ctx.cgContext.scaleBy(x: 1, y: -1) }
        v.layer!.render(in: ctx.cgContext)
    }
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

func pagePictures(_ folder: String) {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let d = AppDelegate()
    d.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
    d.panel.orderOut(nil); d.sounds.volume = 0; d.focus.looks = false; d.blocker.looks = false; d.welcomed = true; d.metPip = true
    func at(_ h: Int, _ m: Int = 0) -> Date { Calendar.current.date(from: DateComponents(year: 2027, month: 6, day: 10, hour: h, minute: m))! }
    let g = d.game, noon = at(14)
    Weather.clock = { noon }; g.holidays = .off; d.decorate()
    func shoot(_ w: NSWindow, _ name: String) {
        w.level = .init(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1); w.orderFrontRegardless(); wait(0.3); snap(w, "\(folder)/\(name).png")
    }
    Stage.moves = false
    for l in ["School", "Work", "Business", "Projects"] where !g.labels.contains(where: { $0.name == l }) { g.addLabel(l) }
    let spans = [1500.0, 3000, 5400, 1500, 2700, 7200, 1500, 3600, 1500, 5400, 3000]
    var k = 0
    for ago in stride(from: 9, through: 1, by: -1) {
        g.now = { noon.addingTimeInterval(Double(-ago) * 86400) }; g.size = .medium
        for _ in 0..<4 { g.label = g.labels[(k * 3 + k / 4) % g.labels.count]; _ = g.finish(worked: spans[k % spans.count], done: k % 3 == 0); k += 1 }
    }
    g.now = { noon }; g.size = .medium
    for (i, m) in [25, 50, 90].enumerated() { g.label = g.labels[i % g.labels.count]; _ = g.finish(worked: Double(m) * 60) }
    g.newGift = nil; g.label = g.labels[1]
    // One for each season, by day and by night. The page shows the one that is outside your window.
    for (month, season) in [(1, "winter"), (4, "spring"), (7, "summer"), (10, "fall")] {
        for (h, light) in [(13, "day"), (23, "night")] {
            let then = Calendar.current.date(from: DateComponents(year: 2027, month: month, day: 14, hour: h))!
            Weather.clock = { then }
            d.today.window?.close(); d.today.show(takeFocus: false); d.today.open(.town); shoot(d.today.window!, "town-\(season)-\(light)"); d.today.open(.today)
        }
    }
    // The timer by itself, in the looks the page shows.
    func timer(_ name: String, _ theme: Theme, _ prepare: (TimerView) -> Void = { _ in }) {
        let m = TimerModel(defaults: UserDefaults()), size = NSSize(width: 230, height: 96)
        let p = NSPanel(contentRect: NSRect(x: 40, y: 120, width: size.width, height: size.height), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.appearance = NSAppearance(named: .darkAqua); p.isOpaque = false; p.backgroundColor = .clear; p.ignoresMouseEvents = true
        let v = TimerView(model: m, theme: theme, frame: NSRect(origin: .zero, size: size))
        m.onChange = { v.refresh() }
        p.contentView = v
        m.start(1500); m.add(-385); prepare(v); v.refresh()
        shoot(p, "timer-" + name); m.reset(); p.orderOut(nil)
    }
    for (name, look) in [("classic", Theme.original), ("snow", .snow), ("ink", .mono), ("tide", .tide), ("horizon", .horizon), ("clay", .clay), ("matcha", .matcha), ("christmas", .christmas),
                         ("aurora", .aurora), ("moonlight", .moon), ("citrus", .citrus), ("melon", .melon), ("blossom", .blossom), ("lavender", .lavender), ("cobalt", .cobalt), ("cloud", .cloud)] { timer(name, look) }
    timer("aim", .original) { $0.wearing = []; $0.aim = "Essay" }
    timer("asks", .original) { $0.wearing = []; $0.question = "YouTube" }
    Weather.clock = { noon }
    shoot(d.today.window!, "today")
    d.today.window!.close()
    UserDefaults().removePersistentDomain(forName: ProcessInfo.processInfo.processName)
}

pagePictures(CommandLine.arguments[1])
exit(0)

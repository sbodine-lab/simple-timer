import AppKit

// Pictures to look at.

/// Every page of every window, behind everything else.
func setupPictures(_ folder: String) {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let d = AppDelegate()
    d.sounds.volume = 0; d.focus.looks = false; d.blocker.looks = false; d.carrier.hands = StillHands()
    d.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
    d.panel.orderOut(nil)
    app.applicationIconImage = NSImage(contentsOfFile: "AppIcon.icns")
    func shoot(_ w: NSWindow, _ name: String) {
        w.level = .init(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
        w.orderFrontRegardless()
        wait(0.1)
        snap(w, "\(folder)/\(name).png")
    }
    Stage.moves = false
    d.settings.show(takeFocus: false)
    let w = d.settings.window!
    for (name, look) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
        w.appearance = NSAppearance(named: look); shoot(w, "setup-\(name)")
    }
    d.focus.on = true; d.blocker.set(["instagram.com", "reddit.com"]); d.settings.refresh(); w.appearance = nil; shoot(w, "setup-blocks"); d.focus.on = false; d.blocker.set([])
    w.close()
    d.welcomed = true; d.metPip = true
    for t in Theme.allCases {
        d.setTheme(t); d.openHome(takeFocus: false); d.today.open(.today); d.today.stage?.settle(); shoot(d.today.window!, "look-\(t.rawValue)-today")
        d.today.open(.town); d.today.stage?.settle(); shoot(d.today.window!, "look-\(t.rawValue)-town"); d.today.window!.close()
        d.settings.show(takeFocus: false); shoot(w, "look-\(t.rawValue)-settings"); w.close()
    }
    d.setTheme(.original); let clock = d.game.now
    for (i, name) in ["after", "fruit", "bloom", "sky"].enumerated() {
        d.game.now = { clock().addingTimeInterval(Double(i) * 7 * 86400) }
        d.settings.show(takeFocus: false); shoot(w, "week-\(name)"); w.close()
        d.defaults.set(i == 0 ? ["aurora"] : ["aurora", "moon", "citrus", "melon", "blossom", "lavender"], forKey: "themes.kept")
    }
    d.game.now = clock; d.defaults.removeObject(forKey: "themes.kept")
    d.setTheme(.original); d.welcomed = false; d.metPip = false
    d.welcome.show(takeFocus: false)
    for (i, p) in Welcome.Page.allCases.enumerated() { d.welcome.go(to: p); shoot(d.welcome.window!, "welcome-\(i + 1)") }
    d.welcome.go(to: .build); d.welcome.demo!.submit("0:01"); for _ in 0..<60 where !d.welcome.built { wait(0.1) }; shoot(d.welcome.window!, "welcome-3b")
    d.welcome.window!.appearance = NSAppearance(named: .darkAqua)
    for p in [Welcome.Page.pip, .work] { d.welcome.go(to: p); shoot(d.welcome.window!, "welcome-dark-\(p)") }
    d.welcome.window!.close()
    let g = d.game
    g.size = .medium
    d.model.reset()
    d.welcomed = true; d.metPip = true; d.focus.looks = false; d.blocker.looks = false; d.carrier.hands = StillHands()
    d.today.show(takeFocus: false); shoot(d.today.window!, "today-1fresh")
    d.today.open(.town); shoot(d.today.window!, "town-1empty"); d.today.open(.pip); shoot(d.today.window!, "pip-1fresh"); d.today.open(.today)
    let first = g.finish(worked: 1500)!; d.dressPip(); d.today.show(takeFocus: false, built: true); shoot(d.today.window!, "gift-1"); g.newGift = nil; g.remove(first); d.today.window!.close()
    let real = Date()
    for (ago, n) in [(5, 4), (4, 2), (3, 4), (2, 5), (1, 4)] {
        g.now = { real.addingTimeInterval(Double(-ago) * 86400) }
        g.size = .medium
        for i in 0..<n { g.label = g.labels[i % 3]; _ = g.finish(worked: 1500, done: i % 2 == 0) }
    }
    g.now = { real }
    g.addLabel("Reading")
    for (i, m) in [25, 50, 45].enumerated() { g.label = g.labels[i]; _ = g.finish(worked: Double(m) * 60) }
    g.label = g.labels[0]; g.newGift = nil
    d.today.show(takeFocus: false); shoot(d.today.window!, "today-2going")
    d.today.window!.appearance = NSAppearance(named: .darkAqua); shoot(d.today.window!, "today-3dark")
    d.today.open(.town); shoot(d.today.window!, "town-3dark"); d.today.window!.appearance = nil; d.today.open(.pip); shoot(d.today.window!, "pip-2going"); d.today.open(.town); shoot(d.today.window!, "town-2going"); d.today.open(.today)
    d.deadlines.add(d.deadlines.read("Exam in 3 days", label: "")!); d.today.show(takeFocus: false); shoot(d.today.window!, "date-1")
    for (i, look) in [NSAppearance.Name.aqua, .darkAqua].enumerated() {
        let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first!
        _ = finder
        d.carrier.show(.init(title: i == 0 ? "Hey. Back we go." : "Again? Come on.", reason: d.deadlines.nudge(d.deadlines.coming[0])), from: d.panel.frame, takes: true, target: { nil }, forWork: i == 0 ? {} : nil) {}
        d.carrier.panel!.appearance = NSAppearance(named: look); wait(0.8); shoot(d.carrier.panel!, "carry-\(i)")
    }
    d.carrier.leave()
    d.today.open(.town); shoot(d.today.window!, "week-0"); d.today.open(.today); d.news.show(takeFocus: false); shoot(d.news.window!, "news"); d.news.window!.close()
    d.begin("25 outline the essay"); d.today.show(takeFocus: false); shoot(d.today.window!, "goal-1running"); d.resetTimer()
    for (guess, spent, done) in [(25.0, 38.0, true), (25, 30, true), (20, 28, true), (45, 50, false)] { d.aims.begin("x", guess: guess * 60); d.aims.close(done: done, worked: spent * 60) }
    g.plantFlag(); d.today.show(takeFocus: false); d.today.open(.town); shoot(d.today.window!, "goal-2town"); d.today.open(.today); shoot(d.today.window!, "goal-3today")
    _ = g.finish(worked: 1500); g.newGift = nil
    d.today.show(takeFocus: false, built: true); shoot(d.today.window!, "today-4done")
    for _ in 0..<80 { _ = g.finish(worked: 1500) }; d.today.open(.town); shoot(d.today.window!, "town-4big"); g.newGift = nil; d.today.open(.pip); shoot(d.today.window!, "pip-3gold")
    d.today.window!.close()
    let v = d.view!, p = d.panel!
    p.setFrameOrigin(NSPoint(x: 40, y: 120))
    v.mouseEntered(with: NSEvent())
    for (i, s) in ["", "54min and 2sec", "45 min school", "until 3:45pm", "banana", "25 outline the essay"].enumerated() { v.field.stringValue = s; v.refresh(); shoot(p, "typed-\(i)") }
    d.setTheme(.clay); v.field.stringValue = "an hour and a half"; v.refresh(); shoot(p, "typed-9")
    v.field.stringValue = ""; v.mouseExited(with: NSEvent()); d.model.start(1); wait(1.1); v.refresh(); shoot(p, "typed-6done")
    forget()
}

/// Opens a copy of what someone has saved, to see that a new version still reads it all:
/// defaults export local.simpletimer saved.plist
func saved(_ file: String, _ folder: String) {
    let data = NSDictionary(contentsOfFile: file) as! [String: Any], d = launch(with: data)
    let g = d.game, count = { (k: String) in (data[k] as? [Any])?.count ?? 0 }
    check(g.sessions.count, count("game.sessions"), "every session"); check(g.labels.count, max(count("game.labels"), 1), "every label"); check(d.view.theme.rawValue, data["theme"] as? String ?? "original", "the theme")
    check(d.model.lastDuration, data["lastDuration"] as? Double ?? 0, "the last time"); check(d.welcomed, data["welcomed"] as? Bool ?? false, "whether the welcome was seen")
    check(d.aims.records.count, count("aims"), "every goal"); check(g.size.rawValue, data["game.size"] as? Int ?? 2, "the size of the day")
    print("  \(g.sessions.count) sessions, \(g.town.count) in town, \(g.labels.map(\.name)), \(d.view.theme), \(d.panel.frame)")
    func shoot(_ w: NSWindow, _ name: String) { wait(0.6); snap(w, "\(folder)/saved-\(name).png") }
    shoot(d.panel, "timer"); d.openHome(takeFocus: false); check(d.today.window?.isVisible, d.welcomed && d.metPip, "opens Today")
    if let w = d.today.window { shoot(w, "today"); d.today.open(.town); d.today.stage?.settle(); shoot(w, "town") }
    d.settings.show(takeFocus: false); shoot(d.settings.window!, "settings")
    result("saved data"); forget()
}

/// Everything in the middle of being touched.
func hands(_ folder: String) {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let d = AppDelegate()
    d.sounds.volume = 0; d.focus.looks = false; d.blocker.looks = false; d.carrier.hands = StillHands(); d.welcomed = true; d.metPip = true
    d.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
    d.panel.orderOut(nil); d.model.reset()
    let g = d.game
    g.size = .medium
    for i in 0..<2 { g.label = g.labels[i]; _ = g.finish(worked: 1500) }; g.newGift = nil
    d.today.show(takeFocus: false)
    let w = d.today.window!
    w.level = .init(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1); w.orderFrontRegardless(); wait(1)
    func all<T: NSView>(_: T.Type) -> [T] { func f(_ v: NSView) -> [T] { ((v as? T).map { [$0] } ?? []) + v.subviews.flatMap(f) }; return f(w.contentView!) }
    func shoot(_ name: String) { wait(0.5); snap(w, "\(folder)/hands-\(name).png") }
    let go = all(BubbleButton.self).first { $0.title == "Start" }!, quiet = all(BubbleButton.self).last!, label = all(LabelTab.self), street = all(StreetView.self)[0], pip = all(PipView.self)[0], stage = d.today.stage!
    for look in [NSAppearance.Name.aqua, .darkAqua] {
        w.appearance = NSAppearance(named: look)
        let n = look == .aqua ? "light" : "dark"
        go.feel(near: true, down: false); quiet.feel(near: true, down: false); label[1].feel(near: true, down: false); street.touch(near: 1, held: nil); all(PressButton.self).forEach { $0.feel(near: true, down: false) }
        shoot("near-" + n)
        go.feel(near: true, down: true); quiet.feel(near: true, down: true); label[1].feel(near: true, down: true); street.touch(near: 1, held: 1)
        shoot("down-" + n)
        go.feel(near: false, down: false); quiet.feel(near: false, down: false); label[1].feel(near: false, down: false); street.touch(near: nil, held: nil); all(PressButton.self).forEach { $0.feel(near: false, down: false) }
    }
    w.appearance = nil
    stage.drift(CGPoint(x: -1, y: 1)); shoot("from-left"); stage.drift(CGPoint(x: 1, y: -1)); shoot("from-right"); stage.drift(.zero)
    pip.pickUp(); pip.drag(to: CGPoint(x: 70, y: 6)); shoot("pip"); pip.letGo()
    forget()
}

func gallery(_ folder: String) {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    func shot(_ name: String, _ theme: Theme, _ size: NSSize, hover: Bool = false, _ prepare: (TimerModel, TimerView) -> Void) {
        store.set(600.0, forKey: "lastDuration")
        let m = TimerModel(defaults: store)
        let p = NSPanel(contentRect: NSRect(x: 40, y: 120, width: size.width, height: size.height),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.appearance = NSAppearance(named: .darkAqua)
        p.isOpaque = false; p.backgroundColor = .clear; p.ignoresMouseEvents = true
        p.level = .init(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1) // behind everything you have open
        let v = TimerView(model: m, theme: theme, frame: NSRect(origin: .zero, size: size))
        m.onChange = { v.refresh() }
        p.contentView = v
        prepare(m, v)
        if hover { v.mouseEntered(with: NSEvent()) }
        p.orderFrontRegardless()
        wait(0.15)
        snap(p, "\(folder)/\(name).png")
        m.reset()
        p.orderOut(nil)
    }
    let medium = NSSize(width: 230, height: 96)
    let running: (TimerModel, TimerView) -> Void = { m, _ in m.start(600); m.add(-155) }
    let finished: (TimerModel, TimerView) -> Void = { m, _ in m.start(1); wait(1.1); store.set(600.0, forKey: "lastDuration") }
    // With names after the folder, only those themes; "sizes" is the part after them. Lets the pictures be split up.
    let only = CommandLine.arguments.dropFirst(3)
    for t in Theme.allCases where only.isEmpty || only.contains(t.rawValue) {
        shot("\(t.rawValue)-1run", t, medium, running)
        shot("\(t.rawValue)-2hover", t, medium, hover: true, running)
        shot("\(t.rawValue)-3paused", t, medium) { m, v in running(m, v); m.togglePause() }
        shot("\(t.rawValue)-4input", t, medium) { _, _ in }
        shot("\(t.rawValue)-4point", t, medium, hover: true) { _, _ in }
        shot("\(t.rawValue)-5done", t, medium, finished)
        shot("\(t.rawValue)-6pip", t, medium) { m, v in v.wearing = ["bow"]; running(m, v) }
        shot("\(t.rawValue)-7asks", t, medium) { m, v in v.wearing = []; running(m, v); v.question = "YouTube" }
        shot("\(t.rawValue)-8waits", t, medium) { m, v in v.wearing = []; running(m, v); m.hold() }
        for (i, a) in [Ask.place("YouTube"), .place("Instagram"), .moveOn(10)].enumerated() { shot("\(t.rawValue)-s\(i)", t, NSSize(width: 150, height: 56)) { m, v in v.wearing = []; running(m, v); v.ask = a } }
        shot("\(t.rawValue)-g1aim", t, medium) { m, v in v.wearing = []; running(m, v); v.aim = "Outline the history essay for Monday" }
        shot("\(t.rawValue)-g2built", t, medium) { m, v in v.wearing = ["bow"]; v.built = "school"; finished(m, v); v.rests = true; v.refresh() }
        shot("\(t.rawValue)-g3hover", t, medium, hover: true) { m, v in v.wearing = []; running(m, v); v.aim = "Outline" }
        shot("\(t.rawValue)-g4done", t, medium) { m, v in v.wearing = []; v.ending = .done; finished(m, v) }
        shot("\(t.rawValue)-g5move", t, medium) { m, v in v.wearing = []; v.ending = .moveOn(10); finished(m, v) }
        shot("\(t.rawValue)-g6praise", t, medium) { _, v in v.praise = "Finished in 23 min" }
        shot("\(t.rawValue)-9cheer", t, medium) { m, v in v.wearing = ["party"]; finished(m, v) }
    }
    guard only.isEmpty || only.contains("sizes") else { return }
    let o = Theme.original
    shot("size-1small-run", o, NSSize(width: 150, height: 56), running)
    shot("size-2small-input", o, NSSize(width: 150, height: 56)) { _, _ in }
    shot("size-3small-done", o, NSSize(width: 150, height: 56), finished)
    shot("size-4small-hover", o, NSSize(width: 150, height: 56), hover: true, running)
    shot("size-5tiny-run", o, NSSize(width: 100, height: 36), running)
    shot("size-6large-hover", o, NSSize(width: 340, height: 140), hover: true, running)
    shot("size-7large-done", o, NSSize(width: 340, height: 140), finished)
    shot("size-8label", o, medium) { m, v in running(m, v); v.showsSize = true }
    shot("size-9typed", o, medium) { _, v in v.field.stringValue = "25" }
    shot("last-minute", o, medium) { m, _ in m.start(600); m.add(-564) }
}

/// What is really on the screen, shadows and glass included. Works for the app's own windows only, and not while the Mac is locked.
func photo(_ w: NSWindow, _ path: String) -> Bool {
    typealias F = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
    guard let s = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else { return false }
    guard let i = unsafeBitCast(s, to: F.self)(.null, 8, UInt32(w.windowNumber), 0)?.takeRetainedValue(), i.width > 10 else { return false }
    try! NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    return true
}

/// Draws a window without the screen, so it also works while the Mac is locked. Glass comes out clear.
func snap(_ w: NSWindow, _ path: String) {
    if ProcessInfo.processInfo.environment["PHOTO"] != nil { w.displayIfNeeded(); CATransaction.flush(); wait(0.25); if photo(w, path) { return }; print("no photo of", path) }
    let v = w.contentView!
    v.wantsLayer = true
    func hideGlass(_ v: NSView) { if v is NSVisualEffectView || v.className.contains("Glass") { v.isHidden = true } else { v.subviews.forEach(hideGlass) } }
    if w.styleMask.contains(.titled) { hideGlass(v) }
    v.layoutSubtreeIfNeeded(); v.displayIfNeeded(); CATransaction.flush()
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(v.bounds.width * 2), pixelsHigh: Int(v.bounds.height * 2), bitsPerSample: 8,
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

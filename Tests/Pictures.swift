import AppKit

// Pictures to look at.

/// Settings in every state worth a look, behind everything else.
func settingsPictures(_ folder: String) {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let d = AppDelegate()
    d.sounds.volume = 0; d.focus.looks = false; d.blocker.looks = false; d.carrier.hands = StillHands(); d.welcomed = true; d.metPip = true
    d.defaults.set(["business", "politics"], forKey: "paper.topics"); d.paper.load = { _, done in done(.nothing) } // never online
    d.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
    d.panel.orderOut(nil); d.defaults.set("Alex", forKey: "you.name")
    func press(_ title: String) {
        func find(_ v: NSView) -> BubbleButton? { (v as? BubbleButton).flatMap { $0.title == title && !$0.isHiddenOrHasHiddenAncestor ? $0 : nil } ?? v.subviews.lazy.compactMap(find).first }
        guard let b = find(d.settings.window!.contentView!) else { failures += 1; return print("FAIL no button \(title)") }
        b.performClick(nil); wait(0.4)
    }
    func shoot(_ name: String, _ theme: Theme = .original, dark: Bool = false, kept: [Theme] = [], then: () -> Void = {}) {
        d.defaults.set(kept.map(\.rawValue), forKey: "themes.kept"); d.setTheme(theme)
        d.settings.show(takeFocus: false)
        let w = d.settings.window!
        w.level = .init(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
        w.appearance = Look.now.night || Look.now.day ? w.appearance : NSAppearance(named: dark ? .darkAqua : .aqua)
        then(); w.orderFrontRegardless(); wait(0.15)
        print("  \(name): \(Int(w.frame.width)) by \(Int(w.frame.height))")
        check(w.frame.height <= 760, true, "\(name) fits on a small screen")
        snap(w, "\(folder)/settings-\(name).png"); w.close()
    }
    let all = Weekly.sets.flatMap(\.themes), three: [Theme] = [.aurora, .citrus, .blossom]
    shoot("none"); shoot("none-dark", dark: true); shoot("three", kept: three); shoot("all", kept: all); shoot("all-dark", .plum, dark: true, kept: all)
    shoot("all-open", .plum, kept: all) { press("Show all") }
    d.focus.on = true; d.blocker.set(["instagram.com", "reddit.com"])
    shoot("blocks", kept: three); shoot("blocks-end", kept: three) { press("More ▾") }
    d.focus.on = false; d.blocker.set([])
    shoot("more", kept: three) { press("More ▾") }; shoot("more-dark", .frost, dark: true) { press("More ▾") }
    for t in [Theme.frost, .thunder, .ember, .puddle] { shoot("on-\(t)", t, kept: three) }

    // How it behaves. The window stays behind everything and never has the keyboard.
    func views<T: NSView>(_: T.Type, _ v: NSView? = nil) -> [T] { let v = v ?? d.settings.window!.contentView!; return ((v as? T).map { [$0] } ?? []) + v.subviews.flatMap { views(T.self, $0) } }
    d.defaults.set(all.map(\.rawValue), forKey: "themes.kept"); d.setTheme(.original); d.settings.show(takeFocus: false)
    let w = d.settings.window!, root = w.contentView!
    w.level = .init(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1); wait(0.2)
    check(w.firstResponder === w, true, "nothing is typed into by accident"); check(app.keyWindow == nil, true, "and the keyboard stays where it was")
    check((root.hitTest(NSPoint(x: 80, y: root.bounds.height - 80)) as? ThemeTile)?.theme, .original, "Classic is where it was")
    func go(_ steps: [Int]) -> Theme { steps.forEach { w.onArrow!($0) }; return d.view.theme }
    check(go([1]), .snow, "right"); check(go([4]), .clay, "down"); check(go([4]), Weekly.now(d.game.now()).themes[1], "down to this week's"); check(go([-4]), .clay, "and up again")
    d.setTheme(.matcha); check(Weekly.now(d.game.now()).themes.contains(go([4])), true, "down from the right side, to the closest one"); let below = go([4]); check(d.themes.mine.contains(below), true, "then to yours")
    check(d.settings.tiles.filter(\.isChosen).map(\.theme), [below], "one is chosen"); d.setTheme(.original); check(go([-1, -4]), .original, "nothing before the first")
    check(d.settings.tiles.count, 16, "one row of yours"); press("Show all"); check(d.settings.tiles.count, 8 + 26, "all of yours"); d.setTheme(.plum); check(d.settings.tiles.last!.isChosen, true, "the last one"); press("Show fewer"); check(d.settings.tiles.contains { $0.theme == .plum && $0.isChosen }, true, "the one that is on stays in sight")
    let words = views(NSTextField.self).map(\.stringValue).joined(separator: " ")
    for (i, s) in Weekly.sets.enumerated() where s.name != Weekly.now(d.game.now()).name { check(words.contains(s.name), false, "set \(i) is not mentioned") }
    // With nothing kept there is no word of what is still to come.
    d.defaults.set([String](), forKey: "themes.kept"); d.setTheme(.original); check(d.settings.tiles.map(\.theme), Theme.originals + Weekly.now(d.game.now()).themes, "eight and two"); check(views(NSTextField.self).contains { $0.stringValue == "Yours" }, false, "and no empty place")
    for t in d.settings.tiles { check(t.accessibilityRole(), .radioButton, "a button for VoiceOver"); check(t.accessibilityLabel(), t.theme.title, "with its name"); check(t.accessibilityValue() as? Int, t.theme == .original ? 1 : 0, "and whether it is on") }
    check(views(NSControl.self).filter { ($0 is NSSwitch || $0 is NSPopUpButton || $0 is NSSegmentedControl || ($0 as? NSTextField)?.isEditable == true) && ($0.accessibilityLabel() ?? "").isEmpty }.count, 0, "every control has a name")
    // Another week with the window open.
    let clock = d.game.now, next = clock().addingTimeInterval(7 * 86400); d.game.now = { next }; d.newDay()
    check(Array(d.settings.tiles.map(\.theme).dropFirst(8).prefix(2)), Weekly.now(next).themes, "the new two"); d.game.now = clock; d.newDay()
    // Your name, also when the window is closed before Return.
    let field = views(NSTextField.self).first { $0.accessibilityLabel() == "What Pip calls you" }!
    check(field.stringValue, "Alex", "your name"); w.makeFirstResponder(field); field.currentEditor()!.string = "  Max   the  Second, first of the long names "
    w.close(); check(d.defaults.string(forKey: "you.name"), "Max the Second, first of", "typed, tidy, and kept")
    d.settings.show(takeFocus: false); w.makeFirstResponder(field); field.currentEditor()!.string = ""; w.makeFirstResponder(nil); check(d.defaults.string(forKey: "you.name"), "", "or none"); w.close()
    result("settings"); forget()
}

/// Every page of every window, behind everything else.
func setupPictures(_ folder: String, only: String? = ProcessInfo.processInfo.environment["ONLY"]) {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let d = AppDelegate(); d.paper.load = { $1(.nothing) } // never online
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
    Stage.moves = false; Today.types = false
    // ONLY=rewards takes just the presents and the wardrobe.
    if only == "rewards" { d.welcomed = true; d.metPip = true; d.model.reset(); rewardPictures(d, shoot); return forget() }
    d.settings.show(takeFocus: false)
    let w = d.settings.window!
    // ONLY=days is quick: what waits for a better moment.
    if only == "days" { w.close(); d.welcomed = true; d.metPip = true; d.model.reset(); dayChecks(d, shoot); return forget() }
    if ProcessInfo.processInfo.environment["ONLY"] == "personal" { w.close(); d.model.reset(); d.today.show(takeFocus: false); welcomePictures(d, shoot); personalPictures(d, shoot); return forget() }
    w.close()
    d.welcomed = true; d.metPip = true
    for t in Theme.allCases {
        d.setTheme(t); d.openHome(takeFocus: false); d.today.open(.today); d.today.stage?.settle(); shoot(d.today.window!, "look-\(t.rawValue)-today")
        d.today.open(.town); d.today.stage?.settle(); shoot(d.today.window!, "look-\(t.rawValue)-town"); d.today.window!.close()
        d.settings.show(takeFocus: false); shoot(w, "look-\(t.rawValue)-settings"); w.close()
    }
    d.setTheme(.original)
    welcomePictures(d, shoot)
    let g = d.game
    g.setLabels(Game.usual)
    g.size = .medium
    d.model.reset()
    d.welcomed = true; d.metPip = true; d.focus.looks = false; d.blocker.looks = false; d.carrier.hands = StillHands()
    d.today.show(takeFocus: false); shoot(d.today.window!, "today-1fresh")
    d.today.open(.town); shoot(d.today.window!, "town-1empty"); d.today.open(.pip); shoot(d.today.window!, "pip-1fresh"); d.today.open(.today)
    d.today.window!.close()
    rewardPictures(d, shoot)
    let real = Date()
    for (ago, n) in [(5, 4), (4, 2), (3, 4), (2, 5), (1, 4)] {
        g.now = { real.addingTimeInterval(Double(-ago) * 86400) }
        g.size = .medium
        for i in 0..<n { g.label = g.labels[i % 3]; _ = g.finish(worked: 1500, done: i % 2 == 0) }
    }
    g.now = { real }
    g.addLabel("Reading")
    for (i, m) in [25, 50, 45].enumerated() { g.label = g.labels[i]; _ = g.finish(worked: Double(m) * 60) }
    g.label = g.labels[0]; g.got = []; g.came = false
    d.today.show(takeFocus: false); shoot(d.today.window!, "today-2going")
    d.today.window!.appearance = NSAppearance(named: .darkAqua); shoot(d.today.window!, "today-3dark")
    d.today.open(.town); shoot(d.today.window!, "town-3dark"); d.today.window!.appearance = nil; d.today.open(.pip); shoot(d.today.window!, "pip-2going"); d.today.open(.town); shoot(d.today.window!, "town-2going"); d.today.open(.today)
    d.deadlines.add(d.deadlines.read("Exam in 3 days", label: "")!); d.today.show(takeFocus: false); shoot(d.today.window!, "date-1")
    for (i, look) in [NSAppearance.Name.aqua, .darkAqua].enumerated() {
        let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first!
        _ = finder
        d.carrier.show(.init(title: i == 0 ? "Pip to the rescue!" : "I saved your spot.", reason: d.deadlines.nudge(d.deadlines.coming[0])), from: d.panel.frame, takes: true, target: { nil }, forWork: i == 0 ? {} : nil) {}
        d.carrier.panel!.appearance = NSAppearance(named: look); wait(0.8); shoot(d.carrier.panel!, "carry-\(i)")
    }
    d.carrier.leave()
    d.today.open(.town); shoot(d.today.window!, "week-0"); d.today.open(.today); d.news.show(takeFocus: false); shoot(d.news.window!, "news"); d.news.window!.close()
    d.begin("25 outline the essay"); d.today.show(takeFocus: false); shoot(d.today.window!, "goal-1running"); d.resetTimer()
    for (guess, spent, done) in [(25.0, 38.0, true), (25, 30, true), (20, 28, true), (45, 50, false)] { d.aims.begin("x", guess: guess * 60); d.aims.close(done: done, worked: spent * 60) }
    g.plantFlag(on: g.sessions.last!); d.today.show(takeFocus: false); d.today.open(.town); shoot(d.today.window!, "goal-2town"); d.today.open(.today); shoot(d.today.window!, "goal-3today")
    paperPictures(d, shoot)
    dayChecks(d, shoot)
    _ = g.finish(worked: 1500); g.got = []; g.came = false
    d.today.show(takeFocus: false, built: true); shoot(d.today.window!, "today-4done")
    for _ in 0..<80 { _ = g.finish(worked: 1500) }; d.today.open(.town); shoot(d.today.window!, "town-4big"); g.got = []; g.came = false; d.today.open(.pip); shoot(d.today.window!, "pip-3many")
    d.today.window!.close()
    personalPictures(d, shoot)
    let v = d.view!, p = d.panel!
    p.setFrameOrigin(NSPoint(x: 40, y: 420))
    Tray.level = .init(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
    for (i, list) in [["Call the bank"], ["Call the bank", "Ask Ana for the notes from Tuesday and whether the reading is on the exam", "Milk"], ["Call the bank", "Ask Ana", "Milk", "Look up flights", "Book the dentist", "Water the plants"]].enumerated() {
        for (n, t) in [("", Theme.original), ("night", .mono), ("day", .snow)] where i == 1 || n.isEmpty { d.setTheme(t); d.tray.show(list.map { .init(at: Date(), text: $0) }); shoot(d.tray.panel!, "tray-\(i)\(n)"); d.tray.hide() }
    }
    d.setTheme(.original)
    d.today.window?.close(); d.dropOffer(); d.defaults.removeObject(forKey: "aims.offered"); d.defaults.set([["at": g.now().timeIntervalSince1970 - 86400, "text": "Outline the essay", "guess": 2700.0, "spent": 2700.0, "done": false] as [String: Any]], forKey: "aims"); d.aims.load()
    d.today.show(takeFocus: false); d.today.open(.today); shoot(d.today.window!, "offer-today"); d.today.window!.close(); d.dropOffer()
    p.setFrameOrigin(NSPoint(x: 40, y: 120))
    v.mouseEntered(with: NSEvent())
    for (i, s) in ["", "54min and 2sec", "45 min school", "until 3:45pm", "banana", "25 outline the essay"].enumerated() { v.field.stringValue = s; v.refresh(); shoot(p, "typed-\(i)") }
    d.setTheme(.clay); v.field.stringValue = "an hour and a half"; v.refresh(); shoot(p, "typed-9")
    v.field.stringValue = ""; v.mouseExited(with: NSEvent()); d.model.start(1); wait(1.1); v.refresh(); shoot(p, "typed-6done")
    forget()
}

/// Presents and the wardrobe, on the first day and long after.
func rewardPictures(_ d: AppDelegate, _ shoot: (NSWindow, String) -> Void) {
    let g = d.game, keys = Backups.keys + ["holiday"], was = keys.map { g.store.object(forKey: $0) }, clock = g.now
    func all<T: NSView>(_: T.Type) -> [T] { func f(_ v: NSView) -> [T] { ((v as? T).map { [$0] } ?? []) + v.subviews.flatMap(f) }; return f(d.today.window!.contentView!) }
    /// A town of `n` sessions with every present opened but the last ones.
    func town(_ n: Int, left: Int, seasons: Bool = false) {
        for k in keys { g.store.removeObject(forKey: k) }
        g.store.set(seasons ? 0 : 2, forKey: "holiday")
        let icons = ["school", "tower", "library", "gym", "home", "cafe", "lab", "bank", "studio", "cabin"], start = clock().addingTimeInterval(-Double(n) * 5 * 3600)
        g.store.set((0..<n).map { ["at": start.addingTimeInterval(Double($0) * 5 * 3600).timeIntervalSince1970, "s": 1500.0, "label": "Work", "icon": icons[$0 % ($0 < 100 ? 4 : 10)]] as [String: Any] }, forKey: "game.sessions")
        g.store.set(n, forKey: "game.best")
        g.store.set([String](), forKey: "pip.have"); g.load()
        var i = 0
        while g.waiting > left { let inside = g.nextPresent!.inside; g.choose(inside[i % 3 == 0 ? inside.count - 1 : 0]); i += 1 }
        if n > 0 { _ = g.receive() }
        d.dressPip()
    }
    /// Many small views on one page.
    func sheet(_ name: String, _ views: [NSView], columns: Int, gap: CGFloat = 8) {
        let cell = views.map(\.frame.size).reduce(NSSize.zero) { NSSize(width: max($0.width, $1.width), height: max($0.height, $1.height)) }, rows = (views.count + columns - 1) / columns
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: CGFloat(columns) * (cell.width + gap) + gap, height: CGFloat(rows) * (cell.height + gap) + gap), styleMask: .borderless, backing: .buffered, defer: false)
        w.isReleasedWhenClosed = false
        let page = NSView(frame: NSRect(origin: .zero, size: w.frame.size)); page.wantsLayer = true
        for (i, v) in views.enumerated() { // each cut to its own frame, so whatever sticks out is seen to be missing
            let box = NSView(frame: NSRect(x: gap + CGFloat(i % columns) * (cell.width + gap), y: page.frame.height - CGFloat(i / columns + 1) * (cell.height + gap), width: v.frame.width, height: v.frame.height))
            v.translatesAutoresizingMaskIntoConstraints = true
            box.wantsLayer = true; box.layer!.masksToBounds = true; box.addSubview(v); v.setFrameOrigin(.zero); page.addSubview(box)
        }
        w.contentView = page
        shoot(w, name)
    }
    town(0, left: 0)
    g.store.set(150, forKey: "game.best"); g.store.set([String](), forKey: "pip.have"); g.load()
    var pairs: [NSView] = [], k = 0
    while let next = g.nextPresent, g.waiting > 0 {
        if next.inside.count == 2 { let looks = next.inside.map(g.showing), hats = looks.contains(where: Pip.hat); for (x, l) in zip(next.inside, looks) { pairs.append(ChoiceTile(x, l, hats: hats) {}) } }
        g.choose(next.inside[k % 3 == 0 ? next.inside.count - 1 : 0]); k += 1
    }
    sheet("reward-pairs", pairs, columns: 10)
    let every = Gift.pool + Gift.work + Gift.worlds + Gift.holidays
    sheet("reward-tiles", every.map { WearTile($0.pictures(eyes: true), $0.name, 88) {} }, columns: 12)
    sheet("reward-worn", every.map { PipView(.happy, [$0.id], side: 150, tall: true) }, columns: 12)
    // The flat pictures, for where nothing moves: the town, the street and menus.
    sheet("reward-flat", [["tophat", "cape"], ["viking", "backpack", "medal"], ["wizard", "cape", "scarf"], ["propeller", "backpack", "duck"], ["patch", "cape", "gold"], ["crown", "wings", "night"]].map { let i = NSImageView(image: Pip.picture(.cheer, $0)); i.imageScaling = .scaleProportionallyUpOrDown; i.setFrameSize(NSSize(width: 160, height: 160)); return i }, columns: 6)
    town(40, left: 0); for x in g.wearing.compactMap(Gift.of) { g.wear(x, false) }
    g.store.set(Array(Set(g.have.map(\.id) + ["tophat", "cape"])).sorted(), forKey: "pip.have"); g.load(); for id in ["tophat", "cape"] { g.wear(Gift.of(id)!, true) }; d.dressPip()
    d.today.show(takeFocus: false); d.today.open(.town); d.today.stage?.settle(); shoot(d.today.window!, "reward-town"); d.today.window!.close()
    for n in [0, 3, 40, 400] {
        town(n, left: n == 3 || n == 40 ? 1 : 0)
        d.today.show(takeFocus: false); shoot(d.today.window!, "reward-\(n)-today")
        d.today.open(.pip); shoot(d.today.window!, "reward-\(n)-wardrobe")
        let page = all(WardrobePage.self)[0]
        if n == 400 { for p in WardrobePage.Group.allCases { page.show(p); shoot(d.today.window!, "reward-\(n)-wardrobe-\(p.rawValue.lowercased())") } }
        if n == 40 { d.today.window!.appearance = NSAppearance(named: .darkAqua); shoot(d.today.window!, "reward-\(n)-wardrobe-dark"); d.today.window!.appearance = nil }
        if g.waiting > 0 {
            d.today.unwrap(); shoot(d.today.window!, "reward-\(n)-present-1")
            all(PresentBox.self)[0].performClick(nil); shoot(d.today.window!, "reward-\(n)-present-2")
            if n == 40 { d.today.window!.appearance = NSAppearance(named: .darkAqua); shoot(d.today.window!, "reward-\(n)-present-2dark"); d.today.window!.appearance = nil }
            all(ChoiceTile.self)[1].performClick(nil); shoot(d.today.window!, "reward-\(n)-present-3")
        }
        d.today.window!.close()
    }
    for n in [99, 199, 299] { // the big ones
        town(n, left: 0); _ = g.finish(worked: 1500); g.got = []
        d.today.show(takeFocus: false); d.today.unwrap(); all(PresentBox.self)[0].performClick(nil); shoot(d.today.window!, "reward-\(n + 1)-present"); d.today.window!.close()
    }
    town(4, left: 0, seasons: true); g.addLabel("Gym", icon: "gym"); g.label = g.labels.last!; for _ in 0..<5 { _ = g.finish(worked: 1500) }; d.dressPip()
    for (i, got) in [[Gift.of("sweatband")!], [Gift.of("aviator")!], [Gift.of("witch")!, Gift.of("shroom")!]].enumerated() { g.got = got; d.today.show(takeFocus: false, built: true); shoot(d.today.window!, "reward-got-\(i + 1)") }
    g.got = []; g.came = false; d.today.window!.close()
    for (k, v) in zip(keys, was) { if let v { g.store.set(v, forKey: k) } else { g.store.removeObject(forKey: k) } }
    g.load(); g.label = g.labels[0]; d.dressPip()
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
    shoot(d.panel, "timer"); d.openHome(takeFocus: false); check(d.today.window?.isVisible ?? false, d.welcomed && d.metPip, "opens Today")
    if let w = d.welcome.window { shoot(w, "welcome"); d.welcome.go(to: .work); shoot(w, "welcome-work") } // with what was there before
    if let w = d.today.window { shoot(w, "today"); d.today.open(.town); d.today.stage?.settle(); shoot(w, "town") }
    d.settings.show(takeFocus: false); shoot(d.settings.window!, "settings")
    result("saved data"); forget()
}

/// Everything in the middle of being touched.
func hands(_ folder: String) {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let d = AppDelegate(); d.paper.load = { $1(.nothing) } // never online
    d.sounds.volume = 0; d.focus.looks = false; d.blocker.looks = false; d.carrier.hands = StillHands(); d.welcomed = true; d.metPip = true
    d.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
    d.panel.orderOut(nil); d.model.reset()
    let g = d.game
    g.size = .medium
    for i in 0..<2 { g.label = g.labels[i]; _ = g.finish(worked: 1500) }; g.got = []; g.came = false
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
    func write(_ v: TimerView, _ s: String) {
        v.window?.makeFirstResponder(v.field) // letter by letter, as it happens
        for c in s { (v.field.currentEditor() as? NSTextView)?.insertText(String(c), replacementRange: NSRange(location: NSNotFound, length: 0)) }
        if ProcessInfo.processInfo.environment["TELL"] != nil { let e = v.field.currentEditor()!; print(v.field.frame, e.frame, e.superview!.frame, e.superview!.bounds) }
    }
    /// Time that has gone by, without waiting for it.
    func counting(_ m: TimerModel, _ passed: Double) {
        var t = 0.0; m.ticks = Ticks(now: { t }, awake: { t }, date: { Date(timeIntervalSince1970: 1_800_000_000 + t) })
        m.start(600, open: true); t = passed; m.refresh()
    }
    func over(_ m: TimerModel, _ extra: Double) {
        var t = 0.0; m.ticks = Ticks(now: { t }, awake: { t }, date: { Date(timeIntervalSince1970: 1_800_000_000 + t) })
        m.start(1500); t = 1500; m.refresh(); m.goOn(here: true); t += extra; m.refresh(); store.set(600.0, forKey: "lastDuration")
    }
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
        shot("\(t.rawValue)-g7record", t, medium) { _, v in v.praise = "Your longest streak yet" }
        for (i, passed) in [300.0, 900].enumerated() { shot("\(t.rawValue)-o\(i + 1)open", t, medium) { m, v in v.wearing = []; counting(m, passed) } }
        shot("\(t.rawValue)-o3hover", t, medium, hover: true) { m, v in v.wearing = []; counting(m, 300) }
        shot("\(t.rawValue)-o4over", t, medium) { m, v in v.wearing = []; over(m, 720) }
        shot("\(t.rawValue)-o5hover", t, medium, hover: true) { m, v in v.wearing = []; v.aim = "Outline the essay"; over(m, 720) }
        shot("\(t.rawValue)-o6calm", t, medium) { m, v in v.wearing = []; over(m, 720); m.stop() }
        shot("\(t.rawValue)-t1hold", t, medium) { m, v in v.wearing = []; running(m, v); v.holding = true }
        shot("\(t.rawValue)-t2typed", t, medium) { m, v in v.wearing = []; running(m, v); v.holding = true; write(v, "Call the bank about the card") }
        shot("\(t.rawValue)-t3offer", t, medium) { _, v in v.offer = ("Outline the essay", "Pick up yesterday’s goal? 45 min"); v.window?.makeFirstResponder(v.field); v.refresh() }
        shot("\(t.rawValue)-9friend", t, medium) { m, v in v.wearing = ["tophat", "cape", "cat"]; v.built = "school"; finished(m, v) }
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
    for (n, s) in [("small", NSSize(width: 150, height: 56)), ("tiny", NSSize(width: 100, height: 36)), ("large", NSSize(width: 340, height: 140))] {
        shot("size-\(n)-over", o, s) { m, _ in over(m, 720) }
        shot("size-\(n)-over-hover", o, s, hover: true) { m, _ in over(m, 720) }
        shot("size-\(n)-open", o, s) { m, _ in counting(m, 4000) }
        shot("size-\(n)-calm", o, s) { m, _ in over(m, 720); m.stop() }
        if n != "tiny" { // it grows for typing
            shot("size-\(n)-hold", o, s) { m, v in running(m, v); v.holding = true }
            shot("size-\(n)-hold-typed", o, s) { m, v in running(m, v); v.holding = true; write(v, "Call the bank about the card, and ask Ana for the notes") }
            shot("size-\(n)-offer", o, s) { _, v in v.offer = ("Outline the history essay for Monday", "Pick up yesterday’s goal? 45 min"); v.window?.makeFirstResponder(v.field); v.refresh() }
        }
    }
    shot("size-8label", o, medium) { m, v in running(m, v); v.showsSize = true }
    shot("size-9typed", o, medium) { _, v in v.field.stringValue = "25" }
    shot("last-minute", o, medium) { m, _ in m.start(600); m.add(-564) }
}

/// Every state of the themes of a set on one page, light above and dark below, to see them next to each other:
/// full, half, nearly done, no timer, finished, with Pip and a goal, pointed at, then small and tiny.
func sheets(_ folder: String) {
    NSApplication.shared.setActivationPolicy(.accessory)
    let medium = NSSize(width: 230, height: 96), small = NSSize(width: 150, height: 56), tiny = NSSize(width: 100, height: 36), gap: CGFloat = 16
    let states: [(NSSize, (TimerModel, TimerView) -> Void)] = [
        (medium, { m, _ in m.start(3000); m.add(-30) }), (medium, { m, _ in m.start(600); m.add(-300) }), (medium, { m, _ in m.start(600); m.add(-550) }), (medium, { _, _ in }), (medium, { m, _ in m.start(0.5) }),
        (medium, { m, v in m.start(600); m.add(-155); v.wearing = ["bow"]; v.aim = "Outline the essay" }), (medium, { m, v in m.start(600); m.add(-200); v.mouseEntered(with: NSEvent()) }),
        (small, { m, _ in m.start(600); m.add(-250) }), (small, { m, _ in m.start(0.5) }), (tiny, { m, _ in m.start(600); m.add(-250) }),
    ]
    let wide = states.reduce(gap) { $0 + $1.0.width + gap }, row = medium.height + gap
    let only = CommandLine.arguments.dropFirst(3)
    for (name, themes) in [("Always", Theme.originals)] + Weekly.sets where only.isEmpty || only.contains(name) {
        let half = row * CGFloat(themes.count) + gap, size = NSSize(width: wide, height: half * 2), root = NSView(frame: NSRect(origin: .zero, size: size))
        root.wantsLayer = true
        for (n, page) in [Look.color(0x1E1E1E), .white].enumerated() {
            let b = NSView(frame: NSRect(x: 0, y: half * CGFloat(n), width: wide, height: half)); b.wantsLayer = true; b.layer!.backgroundColor = page.cgColor; root.addSubview(b)
            for (i, t) in themes.enumerated() {
                var x = gap
                for (s, prepare) in states {
                    store.set(600.0, forKey: "lastDuration")
                    let m = TimerModel(defaults: store), v = TimerView(model: m, theme: t, frame: NSRect(x: x, y: half - row * CGFloat(i + 1) + medium.height - s.height, width: s.width, height: s.height))
                    m.onChange = { [weak v] in v?.refresh() }
                    v.appearance = NSAppearance(named: t.isLight ? .aqua : .darkAqua)
                    b.addSubview(v); prepare(m, v); x += s.width + gap
                }
            }
        }
        wait(1)
        let w = NSPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        w.contentView = root // never shown, only drawn
        snap(w, "\(folder)/sheet-\(name.lowercased().replacingOccurrences(of: " ", with: "-")).png")
    }
}

/// All themes as data. Not part of the source, because it tells what is still to come.
func themeList(_ path: String) {
    func hex(_ v: Int) -> String { String(format: "#%06X", v) }
    let list = Theme.allCases.map { t -> String in
        let p = t.paint, l = Look.of(t), set = Weekly.sets.first { $0.themes.contains(t) }?.name ?? "Always here"
        let all: [(String, String)] = [("name", t.title), ("id", t.rawValue), ("set", set), ("left", hex(p.left))] + (p.edge.map { [("leftTo", hex($0))] } ?? []) + [("tray", hex(p.tray)), ("ink", hex(p.ink)), ("end", hex(p.end)), ("endInk", hex(p.last)),
            ("pageLight", hex(l.page.light)), ("pageDark", hex(l.page.dark)), ("accent", hex(l.accent)), ("accentWord", hex(l.word)), ("idea", p.idea ?? "plain")]
        return "  { " + all.map { "\"\($0.0)\": \"\($0.1)\"" }.joined(separator: ", ") + " }"
    }
    try! ("[\n" + list.joined(separator: ",\n") + "\n]\n").write(toFile: path, atomically: true, encoding: .utf8)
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
    func hideGlass(_ v: NSView) { if v is NSVisualEffectView || ["Glass", "Backdrop", "ScrollPocket"].contains(where: v.className.contains) { v.isHidden = true } else { v.subviews.forEach(hideGlass) } }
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


/// The welcome, with a few choices made, and the buildings to pick from.
func welcomePictures(_ d: AppDelegate, _ shoot: (NSWindow, String) -> Void) {
    d.setTheme(.original); d.welcomed = false; d.metPip = false
    d.welcome.show(takeFocus: false)
    for (i, p) in Welcome.Page.allCases.enumerated() { d.welcome.go(to: p); shoot(d.welcome.window!, "welcome-\(i + 1)") }
    d.welcome.go(to: .build); d.welcome.demo!.submit("0:01"); for _ in 0..<60 where !d.welcome.built { wait(0.1) }; shoot(d.welcome.window!, "welcome-3b")
    // Kinds of work: a few of their own, and then all of them.
    func inside<T: NSView>(_ w: NSWindow, _: T.Type) -> [T] { func f(_ v: NSView) -> [T] { ((v as? T).map { [$0] } ?? []) + v.subviews.flatMap(f) }; return f(w.contentView!) }
    // Half typed when the page turns: a kind of work is kept, and a name never becomes one.
    let kinds = { d.welcome.chosen.map(\.name) }, had = kinds()
    func type(_ s: String, in label: String) { let f = inside(d.welcome.window!, NSTextField.self).first { $0.accessibilityLabel() == label }!; d.welcome.window!.makeFirstResponder(f); f.currentEditor()!.string = s }
    d.welcome.show(takeFocus: false, again: true); d.welcome.go(to: .hello); type("Robin", in: "What Pip calls you"); d.welcome.go(to: .work)
    check(kinds(), had, "a name is not work"); check(d.game.you, "Robin", "but it is kept")
    type("Beekeeping", in: "Something else you work on"); d.welcome.next(); check(d.welcome.page, .day, "on to the next page"); check(kinds(), had + ["Beekeeping"], "with what was typed")
    wait(0.1); check(d.welcome.page, .day, "and it stays there"); d.welcome.chosen.removeLast(); d.game.you = "Alex"; d.welcome.go(to: .work)
    d.welcome.add("LSAT"); d.welcome.add("medicine"); d.welcome.add("Coding"); d.welcome.go(to: .work); shoot(d.welcome.window!, "welcome-4b")
    inside(d.welcome.window!, Pill.self).first { $0.title == "More" }!.performClick(nil); d.welcome.add("My very long name"); d.welcome.go(to: .work); shoot(d.welcome.window!, "welcome-4c")
    d.welcome.window!.appearance = NSAppearance(named: .darkAqua)
    for p in [Welcome.Page.hello, .pip, .build, .work, .day] { d.welcome.go(to: p); shoot(d.welcome.window!, "welcome-dark-\(p)") }
    d.welcome.window!.close()
    // The pictures to pick a building from.
    for look in [NSAppearance.Name.aqua, .darkAqua] {
        let grid = BuildingGrid("courthouse") { _ in }, w = NSPanel(contentRect: grid.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        w.contentView = grid; w.appearance = NSAppearance(named: look); shoot(w, look == .aqua ? "picker" : "picker-dark"); w.close()
    }
}

/// Names, many kinds of work, records, and postcards of a small town and a big one.
func personalPictures(_ d: AppDelegate, _ shoot: (NSWindow, String) -> Void) {
    let g = d.game, clock = g.now
    func fresh() { for k in ["game.sessions", "game.goals", "game.best", "postcard.month", "postcard.wore", "town.name", "you.name"] { d.defaults.removeObject(forKey: k) }; g.load(); d.today.note = nil; d.today.window?.close() }
    func page(_ name: String, built: Bool = false, _ tab: Today.Tab = .today) { d.today.show(takeFocus: false, built: built); if tab != .today { d.today.open(tab) }; g.got = []; g.came = false; if built { d.today.show(takeFocus: false, built: true) }; d.today.stage?.settle(); shoot(d.today.window!, name) }
    fresh(); for d2 in d.deadlines.coming { d.deadlines.remove(d2) }; d.defaults.set(true, forKey: "askedFocus")
    let morning = Calendar.current.date(from: DateComponents(year: 2027, month: 3, day: 3, hour: 9, minute: 20))!; Weather.clock = { g.now() }
    g.now = { morning }; g.you = "Alex"; g.size = .medium; g.setLabels(Game.usual)
    page("you-1"); g.you = "Alexandra Josephine"; page("you-2long"); g.you = "Bartholomew-Maximilian II"; page("you-3toolong"); g.you = "Alex"
    d.today.window!.appearance = NSAppearance(named: .darkAqua); page("you-1dark"); d.today.window!.appearance = nil
    g.setLabels(["Classes", "Job search", "Constitutional law", "Side project", "Writing", "Teaching", "Medicine", "Gardening"].map { Label(name: $0, icon: Kind.building(for: $0) ?? "home") }); page("labels-many"); g.setLabels(Game.usual)
    d.today.edit(.adding); shoot(d.today.window!, "labels-add"); d.today.edit(.renaming(g.labels[1])); shoot(d.today.window!, "labels-rename"); d.today.window!.close()
    // A record on the day it happens.
    for ago in [6, 4, 3] { g.now = { morning.addingTimeInterval(Double(-ago) * 86400) }; for i in 0..<3 { g.label = g.labels[i]; _ = g.finish(worked: 1500) } }
    g.now = { morning }; _ = g.finish(worked: 1500); g.got = []; g.came = false; page("soon-1"); _ = g.finish(worked: 3300); page("record-1", built: true); _ = g.finish(worked: 1500); _ = g.finish(worked: 1500); g.got = []; g.came = false; d.today.note = nil; page("done-1", built: true); d.today.note = nil
    g.townNamed = "Pip Harbor"; page("named-1", .town); d.today.edit(.naming); shoot(d.today.window!, "named-2field"); d.today.window!.close()
    g.townNamed = "Saint Bartholomew on the Hill"; page("named-3long", .town); d.today.window!.appearance = NSAppearance(named: .darkAqua); page("named-3dark", .town); d.today.window!.appearance = nil; d.today.window!.close()
    // Postcards.
    let c = Calendar.current
    func put(_ y: Int, _ m: Int, _ day: Int, _ hour: Int, _ n: Int, _ icons: [Int]) { for i in 0..<n { let at = c.date(from: DateComponents(year: y, month: m, day: day, hour: hour, minute: i))!; g.now = { at }; g.label = g.labels[icons[i % icons.count]]; _ = g.finish(worked: [1500, 3000, 2700, 900][i % 4], done: i % 5 == 0) } }
    func save(_ name: String, _ m: String) { g.got = []; g.came = false; let p = g.postcard(m)!; let i = p.picture()!; try! NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])!.write(to: folderOf(name)) }
    func folderOf(_ n: String) -> URL { URL(fileURLWithPath: CommandLine.arguments[2]).appendingPathComponent("card-\(n).png") }
    g.setLabels(["Classes", "Law", "Writing", "Fitness", "Music"].map { Label(name: $0, icon: Kind.building(for: $0)!) })
    fresh(); g.size = .medium; g.you = "Alex"
    put(2027, 3, 2, 10, 2, [0]); save("1tiny", "2027-03"); put(2027, 3, 8, 15, 4, [1, 2]); put(2027, 3, 21, 18, 5, [1]); g.townNamed = "Pip Harbor"; save("2named", "2027-03")
    for day in 1...20 { put(2027, 4, day, 14, 4, [0, 1, 2, 3, 4]) }; g.townNamed = "Saint Bartholomew on the Hill"; g.tone = .sky; save("3big", "2027-04"); g.tone = .coral; g.townNamed = nil
    put(2027, 12, 20, 22, 3, [2]); save("4night", "2027-12"); put(2028, 9, 29, 20, 3, [4]); save("5dusk", "2028-09")
    let next = c.date(from: DateComponents(year: 2028, month: 10, day: 2, hour: 9))!; g.now = { next }; d.defaults.set("2028-09", forKey: "postcard.month"); d.today.window?.close(); g.got = []; g.came = false
    d.today.show(takeFocus: false); check(d.today.card?.month, "2028-09", "a postcard on the first open of a month"); shoot(d.today.window!, "card-page"); d.today.window!.appearance = NSAppearance(named: .darkAqua); d.today.window!.close(); d.defaults.set("2028-09", forKey: "postcard.month"); d.today.show(takeFocus: false); shoot(d.today.window!, "card-page-dark")
    d.today.window!.appearance = nil; d.today.window!.close(); d.today.show(takeFocus: false); check(d.today.card == nil, true, "only once"); d.today.window!.close()
    fresh(); g.now = clock; g.setLabels(Game.usual); Weather.clock = Date.init
}

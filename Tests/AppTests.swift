import AppKit
import Carbon.HIToolbox

// The whole app, running.

/// The app, running quietly in this process.
func launch(with saved: [String: Any] = [:]) -> AppDelegate {
    forget()
    if !saved.isEmpty { UserDefaults.standard.setPersistentDomain(saved, forName: ProcessInfo.processInfo.processName) }
    let d = AppDelegate(); d.paper.load = { $1(.nothing) } // never online
    NSApplication.shared.setActivationPolicy(.accessory)
    d.sounds.volume = 0
    d.focus.looks = false; d.blocker.looks = false; d.metPip = true
    d.carrier.hands = StillHands()
    d.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
    return d
}
/// A mouse nobody has: the checks say where it is and when it is touched, and the real one is never moved.
final class StillHands: Hands {
    var place = NSPoint(x: 700, y: 500), moved = 100.0, pressed = 100.0, holding = false, puts = 0
    func put(_ p: NSPoint) { place = p; puts += 1 }
}
/// Forgets everything the run saved. It has a name of its own, so this is never the real app's.
func forget() { UserDefaults().removePersistentDomain(forName: ProcessInfo.processInfo.processName) }

/// What you do with it: goals, breaks, what comes next, deadlines, the practice timer.
func use() {
    let d = launch()
    d.welcomed = true; d.model.reset()
    goals(d); next(d); dates(d); practice(d); blocking(d)
    result("use"); forget()
}
/// How it feels and what the season does to it.
func feel() {
    let d = launch()
    d.welcomed = true; d.model.reset()
    touch(); tactile(d); town(); holiday(d); motion(d)
    result("feel"); forget()
}

/// Presses the real buttons and keys.
func ui() {
    let app = NSApplication.shared, d = launch()
    wait(0.3)
    let panel = d.panel!, view = d.view!, model = d.model
    check(panel.isVisible, true, "window shows at launch"); check(model.phase, .timer, "--start works")
    check(panel.isKeyWindow, false, "does not take the keyboard")
    model.reset(); panel.orderOut(nil); panel.orderFrontRegardless(); d.settings.show(takeFocus: false); wait(0.3)
    check(app.keyWindow == nil, true, "waiting for a time, still does not take the keyboard")
    app.windows.first { $0.isVisible && $0.styleMask.contains(.titled) }?.close()
    model.start(600)
    d.setSize(NSSize(width: 230, height: 96)); d.model.minutesOnly = true
    wait(0.8) // the size label hides the buttons for a moment
    let home = NSScreen.main!.visibleFrame
    panel.setFrameOrigin(NSPoint(x: home.midX, y: home.midY))

    func send(_ type: NSEvent.EventType, _ p: NSPoint, clicks: Int = 1) {
        panel.sendEvent(NSEvent.mouseEvent(with: type, location: p, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                           windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: clicks, pressure: 1)!)
    }
    func click(_ p: NSPoint, clicks: Int = 1) { send(.leftMouseDown, p, clicks: clicks); send(.leftMouseUp, p, clicks: clicks) }
    func buttons(_ v: NSView) -> [CapsuleButton] {
        v.isHidden ? [] : ((v as? CapsuleButton).map { [$0] } ?? v.subviews.flatMap(buttons))
    }
    func press(_ tip: String) {
        guard let b = buttons(view).first(where: { $0.toolTip!.hasPrefix(tip) }) else { failures += 1; print("FAIL no button \(tip)"); return }
        click(b.convert(NSPoint(x: b.bounds.midX, y: b.bounds.midY), to: nil))
    }
    func hotKey(_ id: UInt32) {
        var e: EventRef?
        CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed), 0, 0, &e)
        var k = EventHotKeyID(signature: 0x5354_4D52, id: id)
        SetEventParameter(e, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), MemoryLayout<EventHotKeyID>.size, &k)
        SendEventToEventTarget(e, GetApplicationEventTarget())
    }
    func key(_ code: Int, _ text: String) {
        panel.sendEvent(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: panel.windowNumber,
                                         context: nil, characters: text, charactersIgnoringModifiers: text, isARepeat: false, keyCode: UInt16(code))!)
    }

    check(buttons(view).isEmpty, true, "no buttons until you point at it")
    view.mouseEntered(with: NSEvent())
    check(buttons(view).count, 3, "three hover buttons")
    let plus = buttons(view).first { $0.toolTip == "Add 5 minutes" }!, box = plus.convert(plus.bounds, to: view)
    check(view.hitTest(NSPoint(x: box.midX, y: box.maxY + 4)) === plus, true, "a near miss still hits the button")
    press("Add 5 minutes"); check(model.displayText, "15 min", "+5")
    d.addTime(-60, scrolling: true); check(model.displayText, "14 min", "scrolling down"); d.addTime(60, scrolling: true); check(model.displayText, "15 min", "scrolling up")
    click(NSPoint(x: 115, y: 70)); check(model.running, false, "a click pauses"); click(NSPoint(x: 115, y: 70)); check(model.running, true, "and resumes")
    press("Pause"); check(model.running, false, "pause"); press("Resume"); check(model.running, true, "resume")
    hotKey(2); check(panel.isVisible, false, "hide"); hotKey(2); check(panel.isVisible, true, "⌃⌥H shows")
    hotKey(3); check(model.running, false, "⌃⌥P pauses"); hotKey(3); check(model.running, true, "⌃⌥P resumes")
    let before = panel.frame
    hotKey(4); check(panel.frame.width > before.width, true, "⌃⌥= grows"); hotKey(5)
    check(abs(panel.frame.width - before.width) <= 1, true, "⌃⌥- shrinks back")
    d.setSize(NSSize(width: 150, height: 56)); wait(0.8)
    check(buttons(view).count, 3, "small size keeps all three")
    check(buttons(view).allSatisfy { view.bounds.contains($0.convert($0.bounds, to: view)) }, true, "and they fit")
    d.setSize(NSSize(width: 230, height: 96)); wait(0.8)

    // Edges and dragging use the real pointer position, so test the maths directly.
    check(view.edges(at: NSPoint(x: 2, y: 50)), .left, "left edge"); check(view.edges(at: NSPoint(x: 226, y: 92)), [.right, .top], "corner")
    check(view.edges(at: NSPoint(x: 100, y: 50)), [], "middle")
    let f = panel.frame
    d.resize(edges: [.left, .bottom], from: f, by: NSSize(width: -50, height: -20), keepShape: false)
    check(panel.frame, NSRect(x: f.minX - 50, y: f.minY - 20, width: 280, height: 116), "resize from bottom left")
    d.resize(edges: .right, from: f, by: NSSize(width: -500, height: 0), keepShape: false); check(panel.frame.width, 100, "smallest width")
    d.resize(edges: .right, from: f, by: NSSize(width: 230, height: 0), keepShape: true); check(panel.frame.size, NSSize(width: 460, height: 192), "shift keeps shape")
    panel.setFrame(NSRect(x: home.maxX - 240, y: home.maxY - 110, width: 230, height: 96), display: true); d.windowMoved()
    check(panel.frame.origin, NSPoint(x: home.maxX - 242, y: home.maxY - 108), "snaps to the corner")
    panel.setFrameOrigin(NSPoint(x: home.maxX - 20, y: home.midY)); d.windowMoved(); check(panel.frame.maxX, home.maxX - 12, "comes back on screen")

    for menu in [view.menu!, d.applicationDockMenu(app)!] {
        menu.delegate?.menuNeedsUpdate?(menu)
        print("  menu:", menu.items.map { $0.isSeparatorItem ? "|" : $0.title + ($0.submenu.map { " [" + $0.items.map(\.title).joined(separator: ", ") + "]" } ?? "") }.joined(separator: "; "))
    }

    // This part needs the keyboard for a moment, so it waits until nobody is typing.
    func idle() -> Double { CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: .keyDown) }
    for _ in 0..<60 where idle() < 4 { wait(0.5) }
    if idle() < 4 { print("  someone is typing; keyboard checks may be off") }

    // Typing: ⌃⌥T, "0:01", Return, then the alarm and Esc.
    hotKey(1)
    check(model.phase, .input, "⌃⌥T opens typing"); checkAwake(panel.isKeyWindow, true, "has the keyboard")
    for c in ["2", "5"] { key(0, c) }
    check(view.field.stringValue, "25", "typing"); key(126, "\u{F700}"); check(view.field.stringValue, "26", "arrow up")
    view.field.stringValue = "zz"; key(36, "\r"); check(model.phase, .input, "bad text stays")
    view.field.stringValue = ""
    for c in "54min and 2sec" { key(0, String(c)) }
    check(view.field.stringValue, "54min and 2sec", "a long phrase"); check((view.field.currentEditor() as! NSTextView).font, view.field.font, "shrinks while typing")
    check(d.describe("54min and 2sec").hasPrefix("54 min 2 sec, ends "), true, "says what it understood"); check(d.describe("zz"), "Try 25, 1h 30m or 3:45pm", "helps when it does not")
    check(d.describe("45 min school").hasPrefix("45 min, ends"), true, "leaves the label out"); check(view.noteIcon, "school", "and shows its icon"); _ = d.describe("5")
    key(36, "\r"); check(model.displayText, "54:02", "shows the seconds asked for")
    d.submit("+5"); check(model.displayText, "59:02", "+5 adds"); d.submit("10 min break"); check(d.game.onBreak, true, "a break"); d.submit("25 school"); check(d.game.onBreak, false, "back to work")
    check(d.game.label.name, "School", "typed label"); check(model.displayText, "25 min", "typed label keeps the time"); d.focusInput()
    view.field.stringValue = "0:01"; key(36, "\r"); check(model.phase, .timer, "return starts")
    wait(0.1); check(panel.isKeyWindow, false, "gives the keyboard back")
    wait(1.2); check(model.phase, .finished, "alarm"); check(buttons(view).count, 2, "done and again")
    press("Start "); check(model.running, true, "again"); wait(1.2)
    key(53, "\u{1B}"); check(model.phase, .input, "esc stops")
    d.startTimer(1); wait(1.2); click(NSPoint(x: 100, y: 80)); check(model.phase, .input, "click anywhere stops")
    d.startTimer(1); wait(1.2); let keep = model.lastDuration
    d.snooze(); check(model.displayText, "5 min", "+5 after the alarm"); check(model.lastDuration, keep, "+5 keeps the last time")
    model.reset()
    d.setPresets([3, 15]); view.mouseEntered(with: NSEvent()); check(buttons(view).filter { $0.toolTip!.hasPrefix("Start ") }.count, 2, "own quick times")
    d.setPresets([]); check(presetMinutes, standardPresets, "back to the usual quick times")
    press("Start 25"); check(model.displayText, "25 min", "preset button")
    d.focusInput(); check(model.phase, .input, "typing over a running timer"); key(53, "\u{1B}"); check(model.phase, .timer, "esc goes back to it")
    press("End"); check(model.hasTimer, false, "the cross ends it")
    view.mouseExited(with: NSEvent()); check(buttons(view).isEmpty, true, "at rest it is only a time"); view.mouseEntered(with: NSEvent()); check(buttons(view).count, 4, "quick times when you point at it")

    // A finished session builds, and the goal opens the street.
    d.defaults.removeObject(forKey: "town.starter"); d.game.size = .light; _ = d.game.finish(worked: 1500); check(d.today.window == nil, true, "no window yet")
    _ = d.game.finish(worked: 1500); d.game.remove(d.game.today.last!)
    model.start(1); wait(1.2); check(d.game.today.count, 1, "short timers do not count"); check(d.game.town.count, 1, "and build nothing")
    var began = DispatchTime.now().uptimeNanoseconds
    func since() -> String { let s = String(format: "%.0f ms", Double(DispatchTime.now().uptimeNanoseconds - began) / 1e6); began = DispatchTime.now().uptimeNanoseconds; return s }
    // Sounds, with the volume at zero.
    let heard = d.sounds.count
    check(heard > 5, true, "buttons click")
    time("click") { d.sounds.play(.tap) }
    let clicksBefore = d.sounds.count, wasAlarm = d.sounds.alarm
    d.setAlarm(.marimba); check(d.sounds.count, clicksBefore + 1, "picking an alarm plays it"); check(d.sounds.alarm, .marimba, "picks it")
    d.setAlarm(nil); d.sounds.playAlarm(); check(d.sounds.count, clicksBefore + 2, "None only taps")
    d.sounds.clicksOn = false; d.setAlarm(.harp); d.sounds.play(.tap); check(d.sounds.count, clicksBefore + 3, "clicks off still rings")
    d.setAlarm(wasAlarm); d.sounds.stopAlarm(); d.sounds.clicksOn = true
    _ = since(); d.today.show(takeFocus: false); d.today.window!.displayIfNeeded(); CATransaction.flush()
    let first = since(); d.today.show(takeFocus: false); d.today.window!.displayIfNeeded(); CATransaction.flush()
    print("  open Today:", first, "the first time, then", since())
    for n in ["home", "bank", "school", "tower", "hall", "lighthouse", "shop", "cabin", "cup", "balloon", "wheel", "castle", "plot", "clock", "light", "medium", "heavy"] { check(Icon.image(n).size.width > 1, true, "icon \(n)") }
    d.today.show(takeFocus: false, built: true); wait(0.1); check(app.keyWindow == nil, true, "today does not take the keyboard")
    d.today.choose(d.game.labels[0]); check(d.game.today.count, 1, "one session so far"); d.today.window!.close()

    let ours = Weekly.now(d.game.now()).themes[1]
    d.setTheme(ours); let extra = d.game.finish(worked: 1500)!; check(d.weekly.kept, [ours], "a session with this week's theme keeps it"); d.game.remove(extra)
    model.reset(); d.setTheme(.clay); d.settings.show(takeFocus: false)
    wait(0.3)
    if let w = app.windows.first(where: { $0.title == "Pip the Timer" && $0 !== panel && $0.isVisible }) {
        let tile = w.contentView!.hitTest(NSPoint(x: 80, y: w.contentView!.bounds.height - 80))!
        tile.mouseDown(with: NSEvent()); check(view.theme, .original, "clicking the Classic tile picks it")
        w.close()
    } else { failures += 1; print("FAIL no settings window") }

    func bubble(_ title: String) {
        func find(_ v: NSView) -> BubbleButton? { (v as? BubbleButton).flatMap { $0.title == title ? $0 : nil } ?? v.subviews.lazy.compactMap(find).first }
        guard let b = d.welcome.window?.contentView.flatMap(find) else { failures += 1; print("FAIL no bubble \(title)"); return }
        b.performClick(nil)
    }
    model.reset(); d.welcome.show(takeFocus: false); wait(0.2)
    check(app.keyWindow == nil, true, "welcome does not take the keyboard")
    func ms(_ body: () -> Void) -> String { let t = DispatchTime.now().uptimeNanoseconds; body(); d.welcome.window!.displayIfNeeded(); CATransaction.flush(); return String(format: "%.0f ms", Double(DispatchTime.now().uptimeNanoseconds - t) / 1e6) }
    print("  welcome pages:", Welcome.Page.allCases.map { p in ms { d.welcome.go(to: p) } }.joined(separator: ", "), " open settings:", ms { d.settings.show(takeFocus: false); d.settings.window!.displayIfNeeded() }); d.settings.window!.close(); d.welcome.go(to: .hello)
    func inWelcome<T: NSView>(_: T.Type) -> [T] { func all(_ v: NSView) -> [T] { ((v as? T).map { [$0] } ?? []) + v.subviews.flatMap(all) }; return d.welcome.window!.contentView.map(all)! }
    // As someone new, with nothing in town yet.
    let savedGame = ["game.sessions", "game.labels", "game.label", "town.starter"].map { ($0, d.defaults.object(forKey: $0)) }, wasLabels = d.game.labels
    d.defaults.removeObject(forKey: "game.sessions"); d.defaults.removeObject(forKey: "town.starter"); d.game.load(); d.welcomed = false; d.metPip = false; d.welcome.go(to: .hello)
    inWelcome(NSTextField.self).first { $0.isEditable }!.stringValue = " Jo "; bubble("Hi, Pip"); check(d.welcome.page, .pip, "Pip's page"); check(d.game.you, "Jo", "what Pip calls you"); d.game.you = nil; inWelcome(ToneDot.self)[Pip.Tone.allCases.firstIndex(of: .mint)!].performClick(nil); check(d.game.tone, .mint, "a color for Pip"); check(inWelcome(PipView.self)[0].wearing.contains("tone-mint"), true, "seen at once"); inWelcome(ToneDot.self)[0].performClick(nil)
    bubble("That's you"); check(d.welcome.page, .build, "building page")
    let hadTimer = model.hasTimer, lastTime = model.lastDuration
    let demo = inWelcome(TimerView.self)[0]
    inWelcome(Pill.self)[3].performClick(nil); check(demo.field.stringValue, "25 draft the intro", "an example fills in")
    demo.delegate!.submit("54min and 2sec"); check(demo.model.displayText, "54:02", "the example timer runs"); check(demo.model.running, true, "and counts")
    check(model.hasTimer, hadTimer, "but the real one is untouched"); check(model.lastDuration, lastTime, "and nothing is remembered")
    wait(1.2); check(demo.model.remaining < 3000, true, "the minutes fly by"); wait(1.6); check(inWelcome(TownScene.self).count, 1, "and a home lands"); check(d.game.town.map(\.icon), ["home"], "which is kept"); check(d.game.sessions.count, 0, "without counting as work")
    d.welcomed = true; d.metPip = true; d.welcome.window!.close(); d.openHome(takeFocus: false); check(d.today.window!.isVisible, true, "someone who finished the welcome gets Today"); d.today.window!.close()
    d.welcomed = false; _ = d.applicationShouldHandleReopen(app, hasVisibleWindows: false)
    check(d.welcome.window!.isVisible, true, "the icon opens the welcome until it is finished"); check(d.welcome.page, .build, "where it was left")
    let mid = d.welcome.window!.frame, area = d.welcome.window!.screen!.visibleFrame
    check(abs(mid.midX - area.midX) < 2 && abs(mid.midY - area.midY) < 60, true, "in the middle of the screen")
    bubble("Next"); check(d.welcome.page, .work, "kinds of work"); inWelcome(WorkTile.self)[4].performClick(nil); inWelcome(WorkTile.self)[0].performClick(nil); inWelcome(WorkTile.self)[1].performClick(nil); inWelcome(WorkTile.self)[1].performClick(nil)
    bubble("Next"); inWelcome(DayTile.self)[1].performClick(nil); check(d.game.size, .medium, "picks a day"); check(d.welcome.page, .day, "and stays to show it")
    bubble("Back"); bubble("Back"); bubble("Back"); check(d.welcome.page, .pip, "back"); bubble("Skip"); check(d.welcome.page, .day, "skip goes to the end")
    let place = panel.frame
    bubble("10"); check(model.displayText, "10 min", "welcome starts a timer"); check(d.welcome.window == nil, true, "and closes"); check(d.welcomed, true, "and is done"); check(d.game.labels.map(\.name), ["Side project", "Classes"], "with the work that was picked")
    wait(0.8); checkAwake(panel.frame, place, "the timer lands in its place")

    // Someone who saw an earlier welcome keeps their own kinds of work.
    d.metPip = false; d.openHome(takeFocus: false); check(d.welcome.page, .hello, "meets Pip"); bubble("Hi, Pip"); bubble("That's you"); d.welcome.next(); check(d.welcome.page, .day, "skipping what they know"); bubble("Maybe later"); check(d.metPip, true, "once"); check(model.displayText, "10 min", "their timer carries on"); check(d.game.labels.count, 2, "and labels stay"); d.today.window?.close(); wait(0.7)
    for (k, v) in savedGame { if let v { d.defaults.set(v, forKey: k) } else { d.defaults.removeObject(forKey: k) } }
    d.game.setLabels(wasLabels); d.game.load()

    // Staying on task.
    let tube = Focus.site("youtube.com"), docs = Focus.site("docs.google.com")
    d.setFocus(true); d.startTimer(1500); var t = 100.0
    func be(_ p: Focus.Place, for s: Double) { d.focus.arrive(p, at: t); t += s; d.focus.arrive(p, at: t) }
    be(docs, for: 60); check(view.question, nil, "work is never questioned"); be(tube, for: 2); check(view.question, nil, "a glance is fine")
    be(tube, for: 4); check(view.question, "YouTube", "then Pip asks"); check(model.running, true, "while time goes on"); check(buttons(view).map(\.toolTip!), ["Allow for today", "Bring my work to the front"], "yes or no")
    be(docs, for: 1); check(view.question, nil, "leaving answers it"); be(tube, for: 5); press("Allow for today"); check(view.question, nil, "yes"); be(docs, for: 1); be(tube, for: 60); check(model.running, true, "yes lasts for the session"); check(d.focus.wandered, false, "and is not wandering")
    d.startTimer(1500); be(tube, for: 60); check(model.running, true, "and for the day"); d.focus.forget()
    d.startTimer(1500); be(tube, for: 5); press("Bring my work to the front"); check(model.held, true, "no makes the time wait"); check(model.running, false, "really"); check(d.focus.wandered, true, "and counts as wandering")
    carrying(d)
    be(docs, for: 0.1); check(model.running, true, "coming back carries on"); be(tube, for: 3); check(model.running, true, "a moment to turn round"); be(tube, for: 3); check(model.held, true, "then it waits without asking")
    click(NSPoint(x: 115, y: 70)); check(model.running, true, "a click says it was work after all"); be(tube, for: 60); check(model.running, true, "for the day"); d.focus.forget()
    d.startTimer(1500); be(tube, for: 11); check(model.held, true, "remembered next time"); d.setFocus(false); check(model.running, true, "switching it off lets go"); d.focus.unmark(tube.id); d.setFocus(true)
    d.togglePause(); check(model.held, false, "your own pause is just a pause"); d.togglePause(); d.resetTimer(); check(view.question, nil, "nothing left over"); d.setFocus(false); d.startTimer(600)

    // The home window's three sides.
    d.openToday(); d.today.open(.town); check(d.today.tab, .town, "town"); d.today.open(.pip); check(d.today.tab, .pip, "pip"); d.today.window!.close(); d.openToday(); check(d.today.tab, .today, "opens on today"); d.today.window!.close()

    // Every way of clicking the icon ends with a window in front.
    func clickIcon(_ what: String) {
        _ = d.applicationShouldHandleReopen(app, hasVisibleWindows: true); wait(0.05)
        checkAwake(d.today.window!.isVisible && d.today.window!.isKeyWindow, true, "icon, \(what)")
    }
    clickIcon("timer running"); clickIcon("already open"); d.today.window!.close()
    d.hideTimer(); clickIcon("timer hidden"); check(panel.isVisible, true, "and the timer is back"); d.today.window!.close()
    panel.setFrameOrigin(NSPoint(x: 9000, y: 9000)); clickIcon("timer off the screen"); check(NSScreen.screens.contains { $0.frame.contains(NSPoint(x: panel.frame.midX, y: panel.frame.midY)) }, true, "and the timer is back on it"); d.today.window!.close()
    d.togglePause(); clickIcon("timer paused"); d.today.window!.close()
    d.startTimer(1); wait(1.2); clickIcon("alarm ringing"); check(model.phase, .input, "and the alarm stops")
    // Typing in Today.
    func entry() -> TimeEntry { func find(_ v: NSView) -> TimeEntry? { v as? TimeEntry ?? v.subviews.lazy.compactMap(find).first }; return find(d.today.window!.contentView!)! }
    checkAwake(entry().field.currentEditor() != nil, true, "ready to type at once")
    entry().field.stringValue = "banana"; entry().submit(); check(model.hasTimer, false, "nonsense starts nothing"); check(d.today.window!.isVisible, true, "and stays open")
    entry().field.stringValue = "45 min school"; entry().submit(); check(model.displayText, "45 min", "typing in Today starts it"); check(d.game.label.name, "School", "with its label"); check(d.today.window!.isVisible, false, "and closes")
    model.reset(); clickIcon("no timer"); d.today.window!.close()

    func time(_ what: String, _ n: Int = 100, _ body: () -> Void) {
        let t = DispatchTime.now().uptimeNanoseconds
        for _ in 0..<n { body(); view.displayIfNeeded(); CATransaction.flush() }
        print(String(format: "  %@: %.2f ms", what, Double(DispatchTime.now().uptimeNanoseconds - t) / 1e6 / Double(n)))
    }
    var n = 0
    time("pause or resume") { d.togglePause() }
    time("+1 minute") { d.addTime(60) }
    time("status item text", 100) { n += 1; d.setStatus(" \(100 + n) min") }
    time("resize drawing only") { view.needsLayout = true; view.setFrameSize(NSSize(width: 230 + Double(Int.random(in: -3...3)), height: 96)) }
    time("one-second update") { view.refresh() }
    time("resize") { d.resize(edges: .right, from: panel.frame, by: NSSize(width: Int.random(in: -3...3), height: 0), keepShape: false) }
    time("change theme", 40) { d.setTheme(Theme.allCases.randomElement()!) }
    // Pip breathes by the screen's own doing, so the app should have next to nothing to do.
    model.reset(); d.today.show(takeFocus: false); wait(1)
    func used() -> Double { var r = rusage(); getrusage(RUSAGE_SELF, &r); return Double(r.ru_utime.tv_sec + r.ru_stime.tv_sec) + Double(r.ru_utime.tv_usec + r.ru_stime.tv_usec) / 1e6 }
    let cpu = used(); wait(4); let share = (used() - cpu) / 4 * 100
    print(String(format: "  Pip breathing: %.1f%% of one core", share)); check(share < 3, true, "breathing is free"); d.today.window!.close()
    model.reset()
    // Come back in the morning to a session that ran out in the night.
    let had = d.game.sessions.count, t0 = Date().timeIntervalSince1970
    for (k, v) in ["saved.total": 2700.0, "saved.end": t0 - 1000, "saved.worked": 2400, "saved.at": t0 - 1300] { d.defaults.set(v, forKey: k) }
    d.defaults.set(true, forKey: "saved.there"); d.defaults.removeObject(forKey: "saved.paused")
    _ = d.model.restore(); check(d.game.sessions.count, had + 1, "the work counts"); check(d.game.sessions.last?.seconds, 2400, "all forty minutes"); check(d.model.hasTimer, false, "nothing left ringing")
    check(d.today.note?.contains("40 min counted"), true, "and it says so"); d.today.show(takeFocus: false)
    let kept = d.game.sessions.last!; d.game.remove(kept); d.game.putBack(kept); check(d.game.sessions.contains(kept), true, "undo")
    check(d.today.story(of: d.game.week.last!.date).contains { $0.more.hasPrefix("40 min") }, true, "the day tells about it"); d.game.remove(kept); d.today.window!.close()
    d.news.show(takeFocus: false); check(d.news.window!.isVisible, true, "what's new opens"); check(app.keyWindow == nil, true, "quietly"); d.news.window!.close()
    result("app"); forget()
}

/// A whole session with something to finish, on the real timer window.
func goals(_ d: AppDelegate) {
    d.sounds.alarm = nil
    d.focus.looks = false
    if d.model.hasTimer { d.resetTimer() }
    let before = d.game.sessions.count
    func skip(_ s: Double) { d.model.add(-s) }
    check(d.begin("25 outline the essay"), true, "a goal starts a timer"); check(d.model.total, 1500, "for 25 minutes"); check(d.view.aim, "Outline the essay", "it is shown")
    d.reached()
    check(d.model.hasTimer, false, "done early ends it"); check(d.game.sessions.count, before, "seconds of work build nothing"); check(d.aims.records.last?.done, true, "but it is remembered"); check(d.view.praise != nil, true, "a kind word")
    d.begin("25 outline the essay"); skip(1499); wait(1.2)
    check(d.model.finished, true, "time is up"); check(d.view.ending, .done, "did you finish?")
    d.stopAlarm(); check(d.model.finished, true, "the first tap only quiets it")
    d.ended(false); check(d.view.ending, .moveOn(10), "time to move on?")
    d.ended(false); check(d.model.remaining > 598, true, "ten more"); check(d.aims.now?.round, 2, "second round")
    skip(599); wait(1.2); d.ended(false); d.ended(true)
    check(d.model.hasTimer, false, "moved on"); check(d.aims.now == nil, true, "goal let go")
    // Work that ends early counts, breaks never do, and scrolling cannot end anything.
    func pretend(_ s: Double) { d.model.pretendWorked(s) }
    var n = d.game.sessions.count
    d.game.onBreak = false; d.game.label = d.game.labels[1]
    d.begin("45"); pretend(2400); d.resetTimer(); check(d.game.sessions.count, n + 1, "40 of 45 minutes counts"); check(d.game.sessions.last?.seconds, 2400, "for the time worked"); n += 1
    d.begin("45"); pretend(700); d.begin("25 school"); check(d.game.sessions.count, n + 1, "so does moving to a new timer"); check(d.game.sessions.last?.label, d.game.labels[1].name, "under the old label"); n += 1
    d.begin("10 min break"); check(d.game.sessions.count, n, "too short to count"); check(d.model.lastDuration, 1500, "a break is not the usual time")
    pretend(900); d.begin("25"); check(d.game.sessions.count, n, "a break builds nothing"); check(d.game.onBreak, false, "back to work")
    d.begin("25"); pretend(1499); skip(1499); wait(1.2); n += 1; check(d.view.rests, true, "work ends with a break"); d.ended(false); check(d.game.onBreak, true, "the button starts it"); check(d.model.total, 300, "five minutes"); skip(299); wait(1.2); check(d.view.rests, false, "a break ends with work"); d.stopAlarm()
    d.begin("break"); check(d.model.total, 300, "a break is five minutes"); skip(299); wait(1.2); d.startAgain(); check(d.model.total, 1500, "again after a break is work")
    pretend(900); d.begin("+5"); check(d.game.sessions.count, n, "adding time ends nothing")
    for _ in 0..<60 { d.addTime(-60, scrolling: true) }; check(d.model.remaining <= 60 && d.model.remaining > 55, true, "scrolling stops at a minute"); d.resetTimer(); n = d.game.sessions.count
    d.begin("25 call the bank"); pretend(240); d.reached(); check(d.game.sessions.count, n + 1, "a goal reached early counts"); check(d.game.sessions.last?.flag, true, "with a flag")
    d.today.window?.close(); d.game.got = []; d.game.came = false
    // Every question fits, even on a tiny timer.
    for size in [NSSize(width: 150, height: 56), NSSize(width: 100, height: 36)] {
        d.panel.setFrame(NSRect(origin: d.panel.frame.origin, size: size), display: true); d.begin("25 outline the essay"); d.view.question = "YouTube"
        let shown = d.view.subviews.compactMap { $0 as? CapsuleButton }.filter { !$0.isHidden }
        check(shown.count, 2, "both answers on \(Int(size.width))"); check(shown.allSatisfy { d.view.bounds.contains($0.frame) }, true, "inside it")
        d.view.question = nil; check(d.panel.frame.size, size, "back to its size"); d.resetTimer()
    }
    d.panel.setFrame(NSRect(origin: d.panel.frame.origin, size: NSSize(width: 230, height: 96)), display: true)
    d.begin("25 a second goal"); d.begin("10"); check(d.aims.now == nil, true, "a plain timer has no goal"); check(d.view.aim == nil, true, "and shows none")
    skip(599); wait(1.2); check(d.view.ending == nil, true, "a plain ending"); d.stopAlarm(); check(d.model.hasTimer, false, "one tap ends a plain timer")
}

/// Changing tabs: nothing jumps, fast clicking is fine, and it ends exactly where it should.
func motion(_ d: AppDelegate) {
    var s = Spring(0, to: 100), most: CGFloat = 0
    for _ in 0..<60 { s.step(1 / 60); most = max(most, s.x) }
    check(most <= 100, true, "never overshoots"); check(s.rests(), true, "settles within a second")
    var a = Spring(0, to: 100), b = a; a.step(0.1); for _ in 0..<10 { b.step(0.01) }
    check(abs(a.x - b.x) < 0.001, true, "a late frame lands in the same place")

    let t = d.today, g = d.game
    for _ in 0..<14 { _ = g.finish(worked: 1500) }; g.got = []; g.came = false
    func ms(_ body: () -> Void) -> Double { let n = DispatchTime.now().uptimeNanoseconds; body(); return Double(DispatchTime.now().uptimeNanoseconds - n) / 1e6 }
    func ready(_ tab: Today.Tab) -> Double { ms { t.open(tab); t.window!.displayIfNeeded(); CATransaction.flush() } }
    t.show(takeFocus: false); wait(0.4)
    let stage = t.stage!, w = t.window!
    print("  tab ready to move, first time:", [Today.Tab.town, .pip, .today].map { String(format: "%.0f ms", ready($0)) }.joined(separator: ", "))
    wait(0.8)
    print("  and after that:", [Today.Tab.town, .pip, .today].map { let r = ready($0); wait(0.7); return String(format: "%.0f ms", r) }.joined(separator: ", "))
    checkAwake(stage.resting, true, "at rest")

    // Every refresh of a real change, one after the other.
    let frame = w.frame
    t.open(.town)
    var places: [CGFloat] = [stage.sheet!.shift.x], gaps: [Double] = [], lastTick = CACurrentMediaTime(), work = 0.0
    check(places[0], Stage.distance, "comes in from the right")
    let until = Date(timeIntervalSinceNow: 0.8)
    while Date() < until, !stage.resting {
        if locked { stage.step(1 / 60) } else { RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.02)) } // no screen, no frames
        let x = stage.sheet!.shift.x
        if x != places.last { let n = CACurrentMediaTime(); gaps.append((n - lastTick) * 1000); lastTick = n; places.append(x) }
    }
    check(w.frame, frame, "the window itself never moves"); check(places.last, 0, "ends in place")
    let steps = zip(places, places.dropFirst()).map { $0 - $1 }
    check(steps.allSatisfy { $0 >= 0 }, true, "one way, no wobble"); check(steps.max()! < Stage.distance * 0.3, true, "no step is a jump")
    print(String(format: "  page moved in %d steps, the largest %.1f points; between steps %.1f ms typical, %.1f ms at worst", steps.count, steps.max()!, gaps.dropFirst().sorted()[gaps.count / 2], gaps.dropFirst().max()!))
    if CommandLine.arguments.contains("detail") {
        print("   ", zip(places.dropFirst(), gaps).map { String(format: "%.0f@%.0f", $0, $1) }.joined(separator: " "))
        for name in [Today.Tab.today, .pip, .town] {
            let a = ms { t.open(name) }; stage.settle()
            let draws = ms { stage.sheet!.subviews.forEach { _ in }; stage.sheet!.needsDisplay = true; t.window!.displayIfNeeded(); CATransaction.flush() }
            print("   ", name, String(format: "open %.1f draw again %.1f", a, draws)); wait(0.2)
        }
    }
    t.open(.today); work = (0..<20).map { _ in ms { stage.step(0.001); CATransaction.flush() } }.sorted()[10]
    print(String(format: "  one step costs %.2f ms", work))

    // Clicking faster than it moves.
    stage.settle(); t.open(.town); stage.step(0.06)
    let h = w.frame.height; t.open(.pip); check(abs(w.frame.height - h) < 0.6, true, "changing your mind halfway does not jump")
    for k in 0..<12 { t.open(Today.Tab.allCases[k % 3]); stage.step(0.02) }
    let now = t.tab; for _ in 0..<60 { stage.step(1 / 60) }
    check(stage.resting, true, "comes to rest"); check(stage.subviews.compactMap { $0 as? Sheet }.count, 1, "one page is left"); check(w.frame.height, stage.sheet!.frame.height, "at its own height")
    check(stage.sheet!.layer!.opacity, 1, "fully there"); check(t.tab, now, "on the last one clicked"); check(w.frame, frame, "in the same place")
    t.open(.town); w.close(); wait(0.5); check(stage.resting, true, "closing halfway leaves nothing behind"); check(w.alphaValue, 1, "and the window is whole"); t.show(takeFocus: false); wait(0.6); check(w.alphaValue, 1, "and comes up whole, also while the Mac is locked"); w.close()
    t.show(takeFocus: false); wait(0.1); d.openSettings(over: t.window!); wait(0.5)
    check(d.settings.window!.isVisible, true, "settings take over"); checkAwake(d.settings.window!.alphaValue, 1, "in full"); checkAwake(t.window!.isVisible, false, "and the day is closed"); checkAwake(t.window!.alphaValue, 1, "ready for next time")
    d.settings.window!.close()
    while let last = g.sessions.last { g.remove(last) }
}

/// Pip comes along, holds back when pulled far, and always ends up exactly at home.
func touch() {
    let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 300), styleMask: .borderless, backing: .buffered, defer: false)
    let host = NSView(frame: NSRect(x: 0, y: 0, width: 300, height: 300)), p = PipView(.happy, [], side: 104) {}
    w.contentView = host; host.addSubview(p)
    p.pickUp(); check(p.held, true, "picked up"); check(p.mood, .wow, "and surprised")
    p.drag(to: CGPoint(x: 60, y: 20)); for _ in 0..<60 { p.step(1 / 60) }
    let near = p.ball.transform.m41; check(near > 40 && near < 60, true, "close by it follows the hand")
    p.drag(to: CGPoint(x: 2000, y: 0)); for _ in 0..<60 { p.step(1 / 60) }
    check(p.ball.transform.m41 < 230, true, "but never leaves")
    p.letGo(); check(p.held, false, "let go"); var n = 0
    while !p.resting, n < 400 { p.step(1 / 60); n += 1 }
    checkAwake(n < 200, true, "home within three seconds"); checkAwake(CATransform3DIsIdentity(p.ball.transform), true, "exactly at home"); checkAwake(p.mood, .happy, "and itself again")
    p.look(at: NSPoint(x: 300, y: 300)); p.look(at: nil)
    // Rocked, it goes over and comes back a little less far each time.
    let sway = (0...90).map { PipView.sway(0.4, at: Double($0) / 60) }
    check(sway.max()! > 0.3 && sway.max()! < 0.45, true, "over it goes"); check(sway.min()! < -0.1, true, "back past the middle"); check(abs(sway.last!) < 0.01, true, "and upright again")
    for m in [Mood.doubt, .push] { check(Pip.picture(m, []).size.width, 640, "a picture of \(m.rawValue)") }
    // Nods off when nothing happens, but never while it has something to do.
    if Feel.on {
        let usual = PipView.drowsy; PipView.drowsy = 0; defer { PipView.drowsy = usual }
        w.alphaValue = 0; w.orderBack(nil); p.doze(); check(p.dozing, true, "nods off"); check(p.mood, .rest, "eyes shut"); PipView.drowsy = usual
        p.mouseMoved(with: NSEvent.mouseEvent(with: .mouseMoved, location: NSPoint(x: 10, y: 10), modifierFlags: [], timestamp: 0, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 0, pressure: 0)!)
        check(p.dozing, false, "woken"); check(p.mood, .wow, "with a start"); wait(0.8); check(p.mood, .happy, "and up to nothing at all")
        PipView.drowsy = 0; p.doze(); PipView.drowsy = usual
        let there = p.convert(NSPoint(x: 52, y: 40), to: nil)
        func mouse(_ k: NSEvent.EventType) -> NSEvent { NSEvent.mouseEvent(with: k, location: there, modifierFlags: [], timestamp: 0, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 0)! }
        p.mouseMoved(with: mouse(.mouseMoved)); p.mouseDown(with: mouse(.leftMouseDown)); p.mouseUp(with: mouse(.leftMouseUp)); check(p.mood, .happy, "a tap ends the act")
        PipView.drowsy = 0; p.mood = .work; p.doze(); check(p.dozing, false, "not on the job"); w.orderOut(nil)
    }
}

/// Buttons go down and come back, plots lift and settle, and nothing is left out of place or moving.
func tactile(_ d: AppDelegate) {
    let g = d.game
    for _ in 0..<2 { _ = g.finish(worked: 1500) }; g.got = []; g.came = false; g.size = .medium
    d.model.reset(); d.today.show(takeFocus: false); wait(0.9)
    func all<T: NSView>(_: T.Type) -> [T] { func f(_ v: NSView) -> [T] { ((v as? T).map { [$0] } ?? []) + v.subviews.flatMap(f) }; return f(d.today.window!.contentView!) }
    let street = all(StreetView.self)[0], stage = d.today.stage!, still = { (v: NSView) in v.subviews.allSatisfy { CATransform3DIsIdentity($0.layer?.transform ?? CATransform3DIdentity) } }
    let eight = StreetView([], plots: 8, prize: nil, width: 480) // two rows of four, each plot 120 wide
    check(eight.plot(at: NSPoint(x: 180, y: 30)), 5, "finds the plot under the pointer")
    check(eight.plot(at: NSPoint(x: 180, y: 86.4 + 50)), 1, "and the one behind it")
    check(street.plot(at: NSPoint(x: 2, y: street.bounds.height - 1)), nil, "and nothing in the air")
    street.touch(near: 1, held: nil); check(still(street), false, "it comes up"); street.touch(near: 1, held: 1); street.touch(near: nil, held: nil); check(still(street), true, "and settles where it was")
    let drifting = { (all(StreetView.self) as [NSView]).contains { !CATransform3DIsIdentity($0.layer!.sublayerTransform) } }
    stage.drift(CGPoint(x: 1, y: 1)); check(drifting(), true, "depth follows the pointer"); stage.drift(.zero); check(drifting(), false, "and rests without it")
    Stage.moves = false
    stage.drift(CGPoint(x: 1, y: 1)); check(drifting(), false, "with less motion nothing shifts"); street.touch(near: 0, held: nil); check(still(street), true, "or lifts"); street.touch(near: nil, held: nil)
    Stage.moves = true
    let go = all(BubbleButton.self).first { $0.title == "Start" }!
    go.performClick(nil); check(d.model.running, true, "a click on Start starts"); check(go.down, false, "and the key is up again")
    d.model.reset()
    let v = d.view!, p = NSPoint(x: v.bounds.midX, y: v.bounds.midY); d.model.start(600)
    func send(_ t: NSEvent.EventType) { let e = NSEvent.mouseEvent(with: t, location: p, modifierFlags: [], timestamp: 0, windowNumber: d.panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!; t == .leftMouseDown ? v.mouseDown(with: e) : v.mouseUp(with: e) }
    send(.leftMouseDown); check(v.pressed, true, "the timer gives under a finger"); check(d.model.running, true, "but waits for you to let go"); send(.leftMouseUp); check(v.pressed, false, "comes back"); check(d.model.running, false, "and pauses")
    d.model.reset(); d.today.window!.close()
    while let last = g.sessions.last { g.remove(last) }
}

func holiday(_ d: AppDelegate) {
    let cal = Calendar.current
    func at(_ m: Int, _ day: Int, _ y: Int = 2026) -> Date { cal.date(from: DateComponents(year: y, month: m, day: day, hour: 12))! }
    func on(_ m: Int, _ day: Int, _ y: Int = 2026, _ region: String = "US") -> Holiday? { Holiday.on(at(m, day, y), calendar: cal, region: region) }
    check(on(11, 30), nil, "not yet"); check(on(12, 1), .christmas, "from the first"); check(on(1, 1), .christmas, "New Year's Day too"); check(on(1, 2), nil, "then it is over")
    check(on(2, 14), .valentine, "Valentine's"); check(on(2, 15), nil, "and over"); check(on(10, 31), .halloween, "Halloween"); check(on(11, 1), nil, "and over")
    // Easter was April 5 in 2026, March 28 in 2027 and April 16 in 2028. Thanksgiving is the fourth Thursday.
    for (y, m, day) in [(2026, 4, 5), (2027, 3, 28), (2028, 4, 16)] { check(on(m, day, y), .easter, "Easter \(y)"); check(on(m, day + 1, y), nil, "and over") }
    for (y, day) in [(2026, 26), (2027, 25), (2028, 23)] { check(on(11, day, y), .harvest, "Thanksgiving \(y)"); check(on(11, day + 1, y), nil, "and over") }
    for (y, m, day) in [(2026, 2, 17), (2027, 2, 6), (2028, 1, 26)] { check(on(m, day, y), .lunar, "Lunar New Year \(y)"); check(on(m, day - 1, y) == .lunar, false, "not the day before") }
    check(on(7, 4), .july, "the Fourth"); check(on(7, 4, 2026, "FR"), nil, "only in America"); check(on(11, 26, 2026, "GB"), nil, "Thanksgiving too")
    check(Holiday.on(at(3, 9, 2027), began: at(3, 9), calendar: cal), .birthday, "the town has a birthday"); check(Holiday.on(at(3, 9), began: at(3, 9), calendar: cal), nil, "not on its first day")
    check(Holiday.on(at(12, 9, 2027), began: at(12, 9), calendar: cal), .christmas, "a town begun in December keeps its tree"); check(Holiday.birthday(at(12, 9, 2028), at(12, 9)), 2, "and still has a birthday"); check(Holiday.birthday(at(12, 9), at(12, 9)), nil, "from the second year")
    check(Holiday.christmas.greeting(at(1, 1), cal), "Happy New Year", "on the day"); check(Holiday.christmas.greeting(at(7, 1), cal), nil, "not all year, when it is always Christmas")
    check([at(12, 30), at(12, 31), at(1, 1), at(1, 2)].map { Weather($0, holiday: .christmas).newYear }, [false, true, true, false], "fireworks on two nights")
    check(Holiday.birthday.greeting(at(3, 9, 2027), cal, years: 1), "Your town turns one", "and is one"); check(Holiday.christmas.greeting(at(12, 10), cal), nil, "an ordinary day in December")
    for h in Holiday.allCases { for n in h.pieces where !["bigtree", "litpine", "snowman", "sleigh"].contains(n) { check(TownArt.image(n, { var w = Weather(at(7, 7)); w.light = .night; return w }()) != nil, true, "a picture of \(n)") } }
    for g in Gift.worlds + Gift.holidays { check(Bundle.main.path(forResource: "icons/wear-\(g.id)", ofType: "png") != nil || Pip.picture(.happy, [g.id]).size.width > 0, true, "a picture of the \(g.title)") }
    let g = d.game, was = g.now
    defer { g.now = was; g.worldChoice = .year; d.decorate() }
    g.worldChoice = .year; g.now = { at(1, 5) }; d.sounds.alarm = .chime; d.decorate(); g.now = { at(12, 20) }; d.decorate()
    let hat = Gift.of("straw")!, had = g.wearing.filter { $0 != "santa" }
    check(g.wearing.contains("santa"), true, "a Santa hat by itself"); check(d.sounds.alarm, .chime, "and your own alarm"); check(g.nextPresent?.inside.contains(.santa) ?? false, false, "not a present to wait for")
    if g.has(hat) { g.wear(hat, true); check(g.wearing.contains("santa"), false, "another hat replaces it"); check(g.wearing.contains("straw"), true, "and is on") }
    g.wear(.santa, true); check(g.wearing.contains("santa"), true, "Santa again"); check(g.wearing.contains("straw"), false, "one hat at a time")
    g.now = { at(1, 2) }; d.decorate(); check(g.wearing.contains("santa"), false, "gone after New Year"); check(Set(had).isSubset(of: g.wearing), true, "and what was on before")
    // Working through a holiday keeps its outfit.
    g.now = { at(10, 30) }; d.decorate(); check(g.wearing.contains("witch"), true, "a witch hat")
    let s = g.finish(worked: 1500)!; check(g.got.contains(.witch), true, "earned for good"); g.got = []; g.came = false
    g.now = { at(11, 5) }; d.decorate(); check(g.wearing.contains("witch"), false, "put away"); check(g.things.contains(.witch), true, "but in the wardrobe"); check(g.things.contains(.bunny), false, "unlike one never earned")
    g.wear(.witch, true); check(g.wearing.contains("witch"), true, "any day of the year"); g.wear(.witch, false); g.remove(s)
    g.tone = .mint; check(g.wearing.last, "tone-mint", "a color"); g.wear(.santa, true); check(g.wearing.filter { $0.hasPrefix("tone") }.count, 1, "one color"); g.tone = .coral; check(g.wearing.contains { $0.hasPrefix("tone") }, false, "coral is just Pip")
    g.worldChoice = .christmas; check(g.holiday, .christmas, "all year if you like"); g.worldChoice = .plain; g.now = { at(12, 25) }; check(g.holiday, nil, "or not at all")
    for n in ["bigtree", "litpine", "snowman", "sleigh", "plot"] { check(TownArt.image(n, .snowyDay) != nil, true, "a picture of \(n)") }
}

/// Picking what comes next while a timer runs.
func next(_ d: AppDelegate) {
    let g = d.game, t = d.today
    if d.model.hasTimer { d.resetTimer() }
    g.onBreak = false; g.label = g.labels[0]
    func all<T: NSView>(_: T.Type) -> [T] { func f(_ v: NSView) -> [T] { ((v as? T).map { [$0] } ?? []) + v.subviews.flatMap(f) }; return f(t.window!.contentView!) }
    func new() { t.show(takeFocus: false); all(BubbleButton.self).first { $0.title == "New time" }?.performClick(nil) }
    func tab(_ name: String) { all(LabelTab.self).first { $0.title == name }?.performClick(nil) }
    let one = g.labels[0], two = g.labels[1]
    d.begin("45"); d.model.pretendWorked(1500); var n = g.sessions.count
    new(); check(d.planning, true, "choosing the next one"); check(all(TimeEntry.self).count, 1, "with a place to type it")
    tab(two.name); check(g.label, two, "picks another kind"); t.window!.close()
    check(g.label, one, "closing the window forgets it"); check(d.planning, false, "all of it"); check(d.model.running, true, "and the timer runs on")
    new(); tab("Break"); check(d.resting, false, "a break next does not make this one a break"); t.window!.close(); check(g.onBreak, false, "nor when you think better of it")
    new(); tab("Break"); all(TimeEntry.self)[0].submit(); check(g.onBreak, true, "a break picked for next is a break"); check(d.model.total, 300, "of five minutes"); check(g.sessions.count, n + 1, "and the work before it counts"); check(g.sessions.last?.label, one.name, "as what it was"); n += 1
    d.today.window?.close(); g.got = []; g.came = false
    new(); check(g.onBreak, false, "after a break comes work"); tab(two.name); d.model.pretendWorked(1500); all(TimeEntry.self)[0].submit()
    check(g.onBreak, false, "work again"); check(g.sessions.count, n, "and the break built nothing"); check(g.label, two, "for what was picked")
    new(); tab(one.name); d.model.pretendWorked(1500); d.resetTimer(); check(g.sessions.last?.label, two.name, "ending it counts it as what it was"); check(d.planning, false, "and nothing is left over")
    t.window?.close(); g.got = []; g.came = false
    d.begin("break"); d.begin("+5"); check(g.onBreak, true, "more time on a break is still a break"); d.begin("25"); d.begin("break +5"); check(g.onBreak, false, "and on work still work"); d.resetTimer()
    // A day finished with a goal gets its fanfare once.
    d.aims.close(done: false, worked: 0); while let last = g.sessions.last { g.remove(last) }; while g.today.count < g.size.rawValue - 1 { _ = g.finish(worked: 1500) }
    d.begin("25 outline the essay"); d.model.pretendWorked(1499); d.model.add(-1499); wait(1.2); check(d.dayDone, true, "that was the day"); d.ended(true); check(d.dayDone, false, "said once")
    t.window?.close(); while let last = g.sessions.last { g.remove(last) }; g.got = []; g.came = false; d.model.reset()
}

/// Typing a deadline: the name and the date can come one after the other, and Esc leaves only the field.
func dates(_ d: AppDelegate) {
    let t = d.today
    func field() -> NSTextField? { func f(_ v: NSView) -> NSTextField? { (v as? NSTextField).flatMap { $0.identifier?.rawValue == "deadline" ? $0 : nil } ?? v.subviews.lazy.compactMap(f).first }; return f(t.window!.contentView!) }
    func type(_ s: String) { field()!.stringValue = s; t.controlTextDidEndEditing(Notification(name: NSControl.textDidEndEditingNotification, object: field()!)); wait(0.05) }
    func ask() { t.show(takeFocus: false); let i = t.sizeMenu.items.first { $0.title.hasPrefix("Add a deadline") }!; _ = i.target!.perform(i.action) }
    ask(); type("Superday at the bank"); check(field()?.placeholderString, "When is Superday at the b…?", "asks for the date"); check(d.deadlines.coming.count, 0, "nothing yet")
    type("banana"); check(field()?.placeholderString, "When is Superday at the b…?", "still asks")
    type("in 3 days"); check(d.deadlines.coming.first?.title, "Superday at the bank", "puts the two together"); check(field() == nil, true, "and is done")
    d.deadlines.coming.forEach(d.deadlines.remove)
    ask(); check(t.control(field()!, textView: NSTextView(), doCommandBy: #selector(NSResponder.cancelOperation(_:))), true, "Esc is for the field"); check(field() == nil, true, "which goes"); check(t.window!.isVisible, true, "and the window stays")
    t.window!.close()
}

/// The practice timer in the welcome, when someone does not just sit and watch.
func practice(_ d: AppDelegate) {
    let was = d.defaults.object(forKey: "town.starter"), w = d.welcome
    d.welcomed = false; d.metPip = false
    func again() { w.show(takeFocus: false, again: true); w.go(to: .build) }
    func lands(_ what: String) { check(w.built, true, what); check(w.demo?.model.finished ?? false, false, "without an alarm"); w.window!.close() }
    again(); w.demo!.submit("25"); wait(0.8); check(w.built, false, "the minutes fly"); w.demo!.togglePause(); lands("a press gets it there at once")
    again(); w.demo!.submit("0:01"); wait(2.2); lands("a second is enough")
    again(); w.demo!.submit("25"); wait(0.6); w.demo!.addTime(60, scrolling: true); check(w.built, false, "scrolling is let go by"); w.window!.close(); wait(0.2); check(w.demo?.model.hasTimer ?? false, false, "closing stops it")
    w.show(takeFocus: false); check(w.page, .build, "back where it was"); check(w.built, false, "to try again"); w.demo!.submit(""); check(w.demo!.model.running, true, "Return alone takes the pale time"); w.go(to: .pip); check(w.demo!.model.hasTimer, false, "leaving the page stops it")
    w.window!.close(); d.welcomed = true; d.metPip = true
    d.defaults.set(was, forKey: "town.starter")
}

/// Pip takes the pointer to your work, and never once you touch anything.
func carrying(_ d: AppDelegate) {
    let hands = d.carrier.hands as! StillHands, c = d.carrier, area = NSScreen.screens[0].visibleFrame
    let work = NSRect(x: area.midX - 100, y: area.midY - 200, width: 500, height: 400), goal = NSPoint(x: work.midX, y: work.midY + 40)
    c.leave(); wait(1)
    var opened = 0
    func go(takes: Bool = true) { hands.moved = 100; hands.pressed = 100; hands.holding = false; hands.puts = 0; opened = 0; hands.place = NSPoint(x: area.minX + 300, y: area.minY + 300)
        c.show(.init(title: "Pip to the rescue!", reason: "Exam is tomorrow."), from: d.panel.frame, takes: takes, target: { work }) { opened += 1 } }
    func until(_ s: Carrier.Step, _ most: Double = 3) -> Bool { let t = CACurrentMediaTime(); while c.step != s, CACurrentMediaTime() - t < most { wait(0.01) }; return c.step == s }
    // Not in the middle of a word, a click or a drag.
    go(); c.leave(); wait(1.2); hands.pressed = 0.1
    c.show(.init(title: "a", reason: "b"), from: d.panel.frame, takes: true, target: { work }) { opened += 1 }
    wait(0.5); check(c.step, .wait, "waits while you type"); check(c.panel == nil, true, "out of sight"); hands.pressed = 100; hands.holding = true; wait(0.3); check(c.step, .wait, "and while you drag"); c.leave(); check(c.step, .none, "nothing to undo")
    guard !locked else { return }
    go(); check(until(.carry), true, "takes hold"); check(opened, 1, "your work comes up then"); check(NSApplication.shared.keyWindow == nil, true, "without taking the keyboard")
    check(until(.tell), true, "gets there"); check(abs(hands.place.x - goal.x) < 2 && abs(hands.place.y - goal.y) < 2, true, "in the middle of your work, \(hands.place) for \(goal)"); check(hands.puts > 20, true, "smoothly, in \(hands.puts) steps")
    let n = hands.puts; wait(0.5); check(hands.puts, n, "and lets go of it there"); hands.place.x += 400; hands.pressed = 0; wait(1.5); check(c.step, .none, "gone as soon as you work again")
    go(); _ = until(.carry); wait(0.25); hands.moved = 0; wait(0.1); let left = hands.puts; check(c.step, .leave, "a hand on the mouse and Pip lets go"); wait(0.4); check(hands.puts, left, "for good"); _ = until(.none)
    go(); _ = until(.carry); wait(0.1); hands.pressed = 0; wait(0.05); check(c.step, .leave, "so does any key, like Escape"); _ = until(.none)
    go(); _ = until(.reach); hands.pressed = 0; wait(0.05); check(opened, 0, "and before Pip had hold of it nothing opens"); _ = until(.none)
    go(takes: false); check(until(.tell), true, "switched off, Pip only comes along"); check(hands.puts, 0, "and the mouse is yours"); check(opened, 1, "your work still comes up"); c.leave(); _ = until(.none)
}

/// The sites that stay shut.
func blocking(_ d: AppDelegate) {
    let b = d.blocker
    check(Blocker.read("Instagram, https://www.reddit.com/r/all  m.youtube.com, instagram.com"), ["instagram.com", "reddit.com", "youtube.com"], "reads a list")
    b.set(["instagram.com", "example.org"])
    check(b.match("https://www.instagram.com/reels/"), "instagram.com", "any page of it"); check(b.match("http://l.instagram.com"), "instagram.com", "any part of it"); check(b.match("https://notinstagram.com"), nil, "but not a lookalike"); check(b.match("https://example.com/?u=instagram.com"), nil, "or a mention"); check(b.match("file:///instagram.com"), nil, "or a file")
    check(b.on, true, "always"); b.always = false; check(b.on, false, "or only"); b.working = true; check(b.on, true, "with a timer"); b.working = false; b.always = true
    let again = Blocker(defaults: d.defaults); check(again.sites, b.sites, "remembered")
    check(b.words, Blocker.usualWords, "something kind to start with"); b.words = "Say <hi> & \"go\""
    let page = Blocker.page("instagram.com", b.words)!, html = try! String(contentsOf: page, encoding: .utf8)
    check(html.contains("Not Instagram"), true, "says which"); check(html.contains("Say &lt;hi&gt; &amp; &quot;go&quot;"), true, "in your words, as typed"); check(html.contains("http://") || html.contains("https://"), false, "and asks nothing of the internet"); check(html.contains("base64,iVBOR"), true, "with Pip"); check(Blocker.isOwn(page.absoluteString), true, "known as our own")
    b.words = "  "; check(b.words, Blocker.usualWords, "empty is the kind one again")
    d.settings.block("example.org", sure: { gone in gone.isEmpty }); check(b.sites, ["instagram.com", "example.org"], "thinking again keeps it")
    d.settings.block("example.org", sure: { _ in true }); check(b.sites, ["example.org"], "or lets it go"); d.settings.block("", sure: { _ in true }); check(b.on, false, "nothing on the list, nothing blocked")
}

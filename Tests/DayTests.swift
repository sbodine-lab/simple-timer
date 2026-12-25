import AppKit

/// What happens at a bad moment waits for a better one, and what was said yesterday is not said today.
func dayChecks(_ d: AppDelegate, _ shoot: (NSWindow, String) -> Void) {
    let g = d.game, t = d.today, clock = g.now, keys = Backups.keys + ["askedFocus", "paper.asked", "paper.topics"], was = keys.map { d.defaults.object(forKey: $0) }
    func all<T: NSView>(_: T.Type) -> [T] { func f(_ v: NSView) -> [T] { ((v as? T).map { [$0] } ?? []) + v.subviews.flatMap(f) }; return f(t.window!.contentView!) }
    func has(_ s: String) -> Bool { all(NSTextField.self).contains { $0.stringValue.contains(s) } }
    func over(_ minutes: Double) { d.begin("\(Int(minutes))"); d.model.pretendWorked(minutes * 60 - 1); d.model.add(1 - minutes * 60); wait(1.3) }
    func opened() -> Bool { t.window?.isVisible == true }
    func emptied() { while g.waiting > 0, let p = g.nextPresent, let first = p.inside.first { g.choose(first) } }
    let low = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1), drift = "Should Pip bring you back when you drift?", lines = "Want a few headlines on breaks?"
    d.panel.level = low
    for k in keys { d.defaults.removeObject(forKey: k) }
    g.load(); g.size = .light; g.got = []; g.came = false; d.paper.topics = []; d.defaults.removeObject(forKey: "paper.asked")

    // The very first day: one question, and a present goes before it.
    t.window?.close(); d.begin("25"); d.stopAlarm(); d.resetTimer(); _ = g.finish(worked: 1500); g.got = []
    d.begin("break"); t.show(takeFocus: false); t.window!.level = low
    check(has(lines), false, "no question on the first break ever"); d.resetTimer(); t.window!.close()
    _ = g.finish(worked: 1500); g.got = []; t.show(takeFocus: false)
    check(g.waiting > 0, true, "a present waits"); check(has(drift), false, "and goes before the question")
    emptied(); t.refresh(); check(has(drift), true, "then it is asked"); t.window!.close()
    // The next morning is for starting.
    let next = clock().addingTimeInterval(86400); g.now = { next }
    t.show(takeFocus: false); check(has(drift), false, "not first thing in the morning"); t.window!.close()
    _ = g.finish(worked: 1500); g.got = []; emptied(); t.show(takeFocus: false); check(has(drift), true, "again after a session"); t.window!.close()
    // A present somebody never opens is in nobody's way.
    g.load(); d.defaults.removeObject(forKey: "game.sessions"); d.defaults.removeObject(forKey: "pip.opened"); g.load()
    g.now = clock; for _ in 0..<2 { _ = g.finish(worked: 1500) }; g.got = []; t.show(takeFocus: false); check(g.waiting > 0 && g.presentToday, true, "it came today"); check(has(drift), false, "so it goes first"); t.window!.close()
    let quiet = (3...40).first { n in !Gift.presents.contains(n) && !Gift.presents.contains(n - 1) }
    if let quiet {
        while g.sessions.count < quiet - 1 { _ = g.finish(worked: 1500) }
        g.now = { next }; _ = g.finish(worked: 1500); g.got = []
        t.show(takeFocus: false); check(g.waiting > 0 && !g.presentToday, true, "none today"); check(has(drift), true, "asked all the same"); t.window!.close()
    }
    emptied()
    d.defaults.set(true, forKey: "askedFocus")
    d.begin("break"); t.show(takeFocus: false); check(has(lines), true, "headlines are offered on a later day"); d.resetTimer(); t.window!.close()

    // On a call nothing opens. What came is there when you open Today, once.
    g.size = .light; g.now = clock; let gift = g.nextPresent!.inside.first!
    Calls.pretend = true; over(25); g.got = [gift]
    check(opened(), false, "no window on a call"); d.stopAlarm(); d.resetTimer()
    t.show(takeFocus: false); check(has("Pip got"), true, "it is there afterwards"); shoot(t.window!, "day-1later"); t.window!.close()
    t.show(takeFocus: false); check(has("Pip got"), false, "once"); t.window!.close()
    Calls.pretend = false; g.size = .heavy; g.got = []; over(25); d.stopAlarm(); d.resetTimer(); t.window?.close()

    // A record nobody saw is old news the next day, and so is the word on the timer.
    t.say(record: "Your longest one yet"); t.show(takeFocus: false); check(has("Your longest one yet"), true, "said"); t.window!.close()
    t.say(record: "Your longest one yet"); g.now = { next }; t.show(takeFocus: false); check(has("Your longest one yet"), false, "not the day after"); t.window!.close()
    g.now = clock; d.newDay(); d.view.praise = "Finished in 20 min"; g.now = { next }; d.newDay(); check(d.view.praise, nil, "nor on the timer")
    check(Postcard.hours(3600), "1 hour", "one"); check(Postcard.hours(7200), "2 hours", "two"); check(Postcard.hours(9000), "2.5 hours", "and a half"); check(Postcard.hours(2100), "35 minutes", "less than one")

    for (k, v) in zip(keys, was) { d.defaults.set(v, forKey: k) }
    g.now = clock; g.load(); d.newDay(); d.paper.topics = []; d.model.reset(); d.panel.orderOut(nil)
}

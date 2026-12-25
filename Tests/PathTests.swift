import AppKit

// Every way a session can go, each in an app of its own that has just been opened: one building comes out, with the right length,
// a record is said once and in one place, nothing rings on, and the keyboard is back where it was.

/// The app, opened with what is on disk. `after` seconds have gone by since the last one was quit.
private func opened(_ was: Played? = nil, after: Double = 0) -> (AppDelegate, Played) {
    NSApplication.shared.setActivationPolicy(.accessory)
    let d = AppDelegate(); d.paper.load = { $1(.nothing) }
    d.sounds.volume = 0; d.focus.looks = false; d.blocker.looks = false; d.metPip = true
    d.carrier.hands = StillHands()
    let mac = Played(d); d.focus.looks = false
    if let was { mac.time = was.time + after; mac.asleep = was.asleep }
    d.game.now = { mac.app.model.ticks.date() }
    d.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
    d.sounds.alarm = nil
    return (d, mac)
}

func paths() {
    let longest = "Your longest one yet"
    /// Short sessions on other days, so that anything longer is a record. With six of them nothing new comes with the next one, and Today
    /// stays closed. With five there is a present in it, and Today opens by itself.
    func past(_ n: Int) -> [String: Any] {
        let start = Played.start.timeIntervalSince1970 - 40 * 86400
        return ["game.sessions": (0..<n).map { ["at": start + Double($0) * 86400 * 3, "s": 600.0, "label": "Work", "icon": Game.buildings[$0].icon] as [String: Any] }, "welcomed": true, "metPip": true]
    }
    let first = opened(), changed = first.0.model.onChange, finished = first.0.model.onFinish
    /// `told` is how often the record is said, with Today closed and with Today coming up at the end. `builds` nil is a session that was too short.
    func path(_ name: String, builds seconds: Double?, flag: Bool = false, told: (Int, Int) = (1, 1), _ body: (AppDelegate, Played) -> (AppDelegate, Played)?) {
        for comes in [false, true] {
            let name = name + (comes ? ", with Today" : "")
            forget(); UserDefaults.standard.setPersistentDomain(past(comes ? 5 : 6), forName: ProcessInfo.processInfo.processName)
            Calls.pretend = false
            var (d, mac) = first, said = 0, seen = [false, false]
            d.model.onChange = changed; d.model.onFinish = finished // a path that quits takes them away
            d.model.reset(); d.reload(); d.game.worldChoice = .plain; d.game.onBreak = false; d.view.praise = nil; d.today.note = nil
            /// Looks at both places after everything that happens, like someone would.
            func look(_ d: AppDelegate) {
                let now = [d.view.praise, d.today.note].map { $0?.contains(longest) == true }
                for i in 0..<2 where now[i] && !seen[i] { said += 1 }
                seen = now
            }
            Played.saw = look
            defer { Played.saw = { _ in } }
            d.today.window?.close(); d.settings.window?.close(); PaperWindows.key = nil
            let n = d.game.sessions.count
            if let next = body(d, mac) { (d, mac) = next }
            look(d)
            check(d.game.sessions.count - n, seconds == nil ? 0 : 1, "buildings, \(name)")
            if let seconds { check(d.game.sessions.last!.seconds, seconds, "its length, \(name)"); check(d.game.sessions.last!.flag, flag, "a flag, \(name)") }
            if d === first.0, seconds != nil, !comes, told.0 != told.1 { check(d.today.window?.isVisible ?? false, false, "Today stays closed, \(name)") }
            check(d.sounds.ringing, false, "quiet, \(name)")
            check(d.model.finished, false, "nothing waits, \(name)")
            check(PaperWindows.key == nil, true, "the keyboard is back, \(name)")
            check(said, comes ? told.1 : told.0, "times the record is told, \(name): \(d.view.praise ?? "-") / \(d.today.note ?? "-")")
            // And it does not come back with something else.
            if d.model.hasTimer { d.resetTimer() }
            d.view.praise = nil; d.today.note = nil; d.begin("break 5"); check(d.today.note, nil, "an old record at another break, \(name)")
            d.resetTimer()
        }
    }
    func done(_ d: AppDelegate) { d.stopAlarm() }

    path("plain", builds: 1500) { d, m in d.begin("25"); m.pass(1500); check(d.sounds.ringing, true, "it rings"); done(d); return nil }
    path("plain, then a break", builds: 1500) { d, m in d.begin("25"); m.pass(1500); d.ended(false); check(d.resting, true, "a break"); return nil }
    path("plain, a break typed", builds: 1500) { d, m in d.begin("25"); m.pass(1500); d.focusInput(); d.begin("break 5"); return nil }
    path("plain, then the window is opened", builds: 1500) { d, m in d.begin("25"); m.pass(1500); d.openHome(takeFocus: false); return nil }
    path("plain, then new time and never mind", builds: 1500) { d, m in d.begin("25"); m.pass(1500); d.focusInput(); d.cancelInput(); return nil }
    path("too short", builds: nil, told: (0, 0)) { d, m in d.begin("8"); m.pass(480); done(d); return nil }
    path("ended early", builds: 1200, told: (0, 1)) { d, m in d.begin("25"); m.pass(1200); d.endTimer(); return nil }
    path("ended at once", builds: nil, told: (0, 0)) { d, m in d.begin("25"); m.pass(100); d.endTimer(); return nil }
    path("paused for an hour", builds: 1500) { d, m in d.begin("25"); m.pass(600); d.togglePause(); m.pass(3600); d.togglePause(); m.pass(900); done(d); return nil }
    path("another in the middle", builds: 1200, told: (0, 1)) { d, m in d.begin("25"); m.pass(1200); d.begin("30"); m.pass(60); d.endTimer(); return nil }
    path("straight into a break", builds: 1200, told: (0, 1)) { d, m in d.begin("25"); m.pass(1200); d.planNext(); d.planBreak(true); d.begin("5"); check(d.resting, true, "a break"); return nil }
    path("kept going", builds: 1800) { d, m in d.begin("25"); m.pass(1800, using: true); check(d.model.over, true, "over"); check(d.sounds.ringing, false, "no ring under the work"); d.stopped(); done(d); return nil }
    path("kept going and ended from the menu", builds: 1800) { d, m in d.begin("25"); m.pass(1800, using: true); d.endTimer(); done(d); return nil }
    path("kept going until you left", builds: 1800) { d, m in d.begin("25"); m.pass(1800, using: true); m.pass(301); done(d); return nil }
    path("kept going into a break", builds: 1800) { d, m in d.begin("25"); m.pass(1800, using: true); d.begin("break 5"); return nil }
    path("five more", builds: 1800) { d, m in d.begin("25"); m.pass(1500); d.snooze(); m.pass(300); done(d); return nil }
    path("five more, ended early", builds: 1620) { d, m in d.begin("25"); m.pass(1500); d.snooze(); m.pass(120); d.resetTimer(); return nil }
    path("open", builds: 1500) { d, m in d.begin("open"); m.pass(1500); d.stopped(); done(d); return nil }
    path("open, too short", builds: nil, told: (0, 0)) { d, m in d.begin("open"); m.pass(300); d.stopped(); return nil }
    path("open, a set end after all", builds: 1500) { d, m in d.begin("open"); m.pass(1200); d.addTime(300); m.pass(300); done(d); return nil }
    path("open with a goal", builds: 1500, flag: true) { d, m in d.begin("open outline the essay"); m.pass(1500); d.reached(); return nil }

    let goal = "25 outline the essay"
    path("a goal, reached", builds: 1500, flag: true) { d, m in d.begin(goal); m.pass(1500); d.ended(true); return nil }
    path("a goal, reached early", builds: 1200, flag: true) { d, m in d.begin(goal); m.pass(1200); d.reached(); return nil }
    path("a goal, reached at once", builds: nil, told: (0, 0)) { d, m in d.begin(goal); m.pass(100); d.reached(); return nil }
    path("a goal, quieted first", builds: 1500, flag: true) { d, m in d.begin(goal); m.pass(1500); d.stopAlarm(); check(d.model.finished, true, "the answer is still wanted"); d.ended(true); return nil }
    path("a goal, moved on", builds: 1500) { d, m in d.begin(goal); m.pass(1500); d.ended(false); d.ended(true); return nil }
    path("a goal, tapped away", builds: 1500) { d, m in d.begin(goal); m.pass(1500); d.stopAlarm(); d.stopAlarm(); return nil }
    path("a goal, another round", builds: 2100, flag: true) { d, m in d.begin(goal); m.pass(1500); d.ended(false); d.ended(false); m.pass(600); d.ended(true); return nil }
    path("a goal, three rounds", builds: 2400) { d, m in d.begin(goal); m.pass(1500); d.ended(false); d.ended(false); m.pass(600); d.ended(false); d.ended(false); m.pass(300); d.ended(false); d.ended(true); return nil }
    path("a goal, a round broken off", builds: 1800) { d, m in d.begin(goal); m.pass(1500); d.ended(false); d.ended(false); m.pass(300); d.resetTimer(); return nil }
    path("a goal, kept going", builds: 1800, flag: true) { d, m in d.begin(goal); m.pass(1800, using: true); d.reached(); return nil }
    path("a goal, kept going and broken off", builds: 1800) { d, m in d.begin(goal); m.pass(1800, using: true); d.endTimer(); return nil }
    path("a goal, new time instead of an answer", builds: 1500, told: (0, 1)) { d, m in d.begin(goal); m.pass(1500); d.focusInput(); d.begin("30"); m.pass(60); d.resetTimer(); return nil }
    path("a goal, a break instead of an answer", builds: 1500) { d, m in d.begin(goal); m.pass(1500); d.begin("break 5"); return nil }

    // Shut, locked and quit.
    path("slept through", builds: 1400) { d, m in d.begin("25"); m.pass(600); m.sleep(100); m.pass(800); done(d); return nil }
    path("time up while it slept", builds: 1200) { d, m in d.begin("25"); m.pass(1200); m.sleep(4000); check(d.model.hasTimer, false, "gone when you are back"); check(d.sounds.ringing, false, "no alarm hours later"); return nil }
    path("time up on a Mac nobody was at", builds: 1500) { d, m in d.begin("25"); m.pass(1500); m.pass(3600); done(d); return nil }
    path("a goal, up while it slept", builds: 1200, flag: true) { d, m in d.begin(goal); m.pass(1200); m.sleep(4000); check(d.model.finished, true, "still asking"); d.ended(true); return nil }
    path("open, and shut", builds: 1200) { d, m in d.begin("open"); m.pass(1200); m.sleep(4000); m.pass(1); return nil }
    func quit(_ d: AppDelegate) { d.applicationWillTerminate(Notification(name: NSApplication.willTerminateNotification)); d.model.onChange = {}; d.model.onFinish = {} }
    path("quit in the middle", builds: 1500) { d, m in d.begin("25"); m.pass(600); quit(d); let (e, n) = opened(m, after: 5); check(e.model.running, true, "running again"); n.pass(895); check(e.model.finished, true, "on time"); let s = e.model.worked; e.stopAlarm(); check(s >= 1495, true, "worked \(s)"); e.game.grow(e.game.sessions.last!, to: 1500); return (e, n) }
    path("quit while paused", builds: 1500) { d, m in d.begin("25"); m.pass(600); d.togglePause(); quit(d); let (e, n) = opened(m, after: 5000); check(e.model.running, false, "still paused"); e.togglePause(); n.pass(900); done(e); return (e, n) }
    path("quit, and the end went by", builds: 1200) { d, m in d.begin("25"); m.pass(1200); quit(d); let (e, n) = opened(m, after: 5000); check(e.sounds.ringing, false, "no alarm"); return (e, n) }
    path("quit while the time is up", builds: 1500, told: (0, 1)) { d, m in d.begin("25"); m.pass(1500); quit(d); let (e, n) = opened(m, after: 60); check(e.model.hasTimer, false, "nothing left"); return (e, n) }
    path("a goal, quit before the answer", builds: 1500, told: (0, 1)) { d, m in d.begin(goal); m.pass(1500); quit(d); let (e, n) = opened(m, after: 60); check(e.aims.now, nil, "closed"); check(e.aims.records.last?.spent, 1500, "with what it took"); return (e, n) }
    path("a goal, quit in the second round", builds: 2100, flag: true) { d, m in d.begin(goal); m.pass(1500); d.ended(false); d.ended(false); m.pass(300); d.togglePause(); quit(d); let (e, n) = opened(m, after: 60); e.togglePause(); n.pass(300); e.ended(true); return (e, n) }
    path("kept going, quit", builds: 1800, flag: false) { d, m in d.begin("25"); m.pass(1700, using: true); quit(d); let (e, n) = opened(m, after: 2); n.pass(100, using: true); e.stopped(); done(e); return (e, n) }
    path("open, quit", builds: 1500) { d, m in d.begin("open"); m.pass(1000); quit(d); let (e, n) = opened(m, after: 5); n.pass(500); e.stopped(); done(e); return (e, n) }
    path("open, quit for the night", builds: 1500) { d, m in d.begin("open"); m.pass(1500); quit(d); let (e, n) = opened(m, after: 30000); return (e, n) }
    path("a break, quit", builds: nil, told: (0, 0)) { d, m in d.begin("break 5"); m.pass(100); quit(d); let (e, n) = opened(m, after: 5); check(e.resting, true, "still a break"); n.pass(200); check(e.model.finished, true, "over"); done(e); check(e.resting, false, "and work again"); return (e, n) }
    path("a long break", builds: nil, told: (0, 0)) { d, m in d.begin("break 45"); m.pass(2700); done(d); return nil }
    path("a break ended early", builds: nil, told: (0, 0)) { d, m in d.begin("break 45"); m.pass(1500); d.resetTimer(); return nil }
    path("work in the middle of a break", builds: 1500) { d, m in d.begin("break 45"); m.pass(1500); d.begin("25"); check(d.resting, false, "work"); m.pass(1500); done(d); return nil }

    // What it built was taken away in Today: the flag goes on nothing else.
    path("taken away meanwhile", builds: nil, told: (0, 1)) { d, m in d.begin(goal); m.pass(1500); d.game.remove(d.game.sessions.last!); d.ended(true); check(d.game.sessions.last!.flag, false, "no flag on an old one"); return nil }
    forget()
}

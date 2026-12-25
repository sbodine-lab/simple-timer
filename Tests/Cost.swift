import AppKit

/// What it costs to leave Today open with a timer running, and to keep the pointer moving over it. In parts of one core.
func cost() {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let d = AppDelegate(); d.paper.load = { $1(.nothing) } // never online
    d.sounds.volume = 0; d.focus.looks = false; d.blocker.looks = false; d.carrier.hands = StillHands(); d.welcomed = true; d.metPip = true
    d.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
    for _ in 0..<2 { _ = d.game.finish(worked: 1500) }; d.game.got = []; d.game.came = false
    d.model.start(1500)
    d.today.show(takeFocus: false); wait(3)
    func spent() -> Double { var u = rusage(); getrusage(RUSAGE_SELF, &u); return Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6 }
    func measure(_ what: String, _ seconds: Double, _ each: ((Int) -> Void)? = nil) {
        let a = spent(), t = Date()
        var n = 0
        let r = each.map { f in Timer.scheduledTimer(withTimeInterval: 1 / 60, repeats: true) { _ in f(n); n += 1 } }
        wait(seconds); r?.invalidate()
        print("  \(what): \(String(format: "%.2f", (spent() - a) / Date().timeIntervalSince(t) * 100))% of one core")
    }
    let w = d.today.window!
    print("  on screen: \(w.occlusionState.contains(.visible))")
    measure("Today open", 12)
    measure("pointer moving over it", 8) { n in
        let a = Double(n) / 40, p = NSPoint(x: w.frame.width * (0.5 + 0.4 * cos(a)), y: w.frame.height * (0.5 + 0.4 * sin(a * 1.3)))
        let e = NSEvent.mouseEvent(with: .mouseMoved, location: p, modifierFlags: [], timestamp: 0, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 0, pressure: 0)!
        func go(_ v: NSView) { if !v.trackingAreas.isEmpty { v.mouseMoved(with: e) }; v.subviews.forEach(go) }
        go(w.contentView!)
    }
    // The Mac draws these by itself for as long as the window is on screen, so there should be few, and never more by accident.
    func endless(_ l: CALayer) -> Int { (l.animationKeys() ?? []).filter { l.animation(forKey: $0)!.repeatCount > 1000 }.count + (l.sublayers ?? []).map(endless).reduce(0, +) }
    print("  always moving: \(endless(w.contentView!.layer!)) on Today", terminator: ""); d.today.open(.town); wait(1.5); print(", \(endless(w.contentView!.layer!)) in the town")
    w.close(); d.model.reset()
    forget()
}

import AppKit
import ObjectiveC

// Staying on task, going on past the end, counting up and holding a thought: the whole app, out of sight.
// The screen, the clocks, the hands and the calls are all played here, so nothing depends on what is going on at this Mac.

/// Windows that open and take the keyboard only on paper. Nothing appears, and nobody's typing is interrupted.
enum PaperWindows {
    static var shown = Set<ObjectIdentifier>(), key: NSWindow?
    static func install() {
        func swap(_ name: String, _ block: Any) {
            let s = NSSelectorFromString(name)
            // Where the app's own windows find it: some of these belong to the panel, some to the window.
            for c in [NSWindow.self, NSPanel.self] as [AnyClass] { if let m = class_getInstanceMethod(c, s) { method_setImplementation(m, imp_implementationWithBlock(block)) } }
        }
        func front(_ w: NSWindow) { shown.insert(ObjectIdentifier(w)) }
        func take(_ w: NSWindow) {
            guard w.canBecomeKey, key !== w else { return }
            let old = key
            key = w
            old?.resignKey()
            w.becomeKey()
        }
        let order: @convention(block) (NSWindow, Any?) -> Void = { w, _ in front(w) }
        let plain: @convention(block) (NSWindow) -> Void = { front($0) }
        let both: @convention(block) (NSWindow, Any?) -> Void = { w, _ in front(w); take(w) }
        let key1: @convention(block) (NSWindow) -> Void = { take($0) }
        let out: @convention(block) (NSWindow, Any?) -> Void = { w, _ in shown.remove(ObjectIdentifier(w)); if key === w { key = nil; w.resignKey() } }
        let shut: @convention(block) (NSWindow) -> Void = { w in w.orderOut(nil) }
        let seen: @convention(block) (NSWindow) -> Bool = { shown.contains(ObjectIdentifier($0)) }
        let isKey: @convention(block) (NSWindow) -> Bool = { key === $0 }
        swap("orderFront:", order); swap("orderFrontRegardless", plain); swap("makeKeyAndOrderFront:", both); swap("makeKeyWindow", key1)
        swap("orderOut:", out); swap("close", shut); swap("isVisible", seen); swap("isKeyWindow", isKey)
    }
}

/// A Mac to play with: what is in front, what time it is, whose hands are where.
final class Played {
    /// Whoever wants to look at the screen each time a while has gone by.
    static var saw: (AppDelegate) -> Void = { _ in }
    var time = 10_000.0, asleep = 0.0, sight = Focus.Sight.nothing
    /// Time goes by, with someone looking every second and a half like the app does.
    let app: AppDelegate, hands: StillHands
    var typing = false
    let me = NSRunningApplication.current
    static let start = Date(timeIntervalSince1970: 1_800_000_000)

    init(_ d: AppDelegate) {
        app = d
        hands = d.carrier.hands as! StillHands
        d.model.ticks = Ticks(now: { [unowned self] in time + asleep }, awake: { [unowned self] in time }, date: { [unowned self] in Self.start.addingTimeInterval(time + asleep) })
        d.focus.now = { [unowned self] in time }
        d.focus.date = { [unowned self] in Self.start.addingTimeInterval(time + asleep) }
        d.carrier.now = { [unowned self] in time }
        d.focus.see = { [unowned self] tell in tell(sight) }
        d.focus.looks = true
    }
    func at(_ site: String) { let p = Focus.place(at: "https://" + site)!; sight = .at(p, usual: Focus.often(p.id), Spot(app: me, address: "https://" + site, place: p)) }
    func inApp(_ id: String, _ name: String) { sight = .at(.init(id: id, name: name), usual: Focus.often(id), Spot(app: me, address: nil, place: .init(id: id, name: name))) }
    /// Lets seconds go by. `using` is someone at the keys all that time.
    func pass(_ s: Double, using: Bool = false) {
        var left = s
        while left > 0 {
            let step = min(0.5, left)
            time += step; left -= step
            hands.pressed = using || typing ? 0.2 : hands.pressed + step
            hands.moved += step
            app.model.refresh()
            if app.focus.watching { app.focus.look() }
            app.carrier.quiet()
            app.lookNow()
        }
        Self.saw(app)
    }
    /// The Mac is shut for a while.
    func sleep(_ s: Double) { asleep += s; hands.pressed += s; hands.moved += s; app.model.refresh(); app.carrier.quiet(); Self.saw(app) }
}

func work() {
    calls(); moments(); places(); browsers(); watching(); counting(); openWord()
    PaperWindows.install()
    HotKeys.listens = false
    let d = launch()
    d.welcomed = true; d.model.reset(); d.sounds.alarm = nil
    let mac = Played(d)
    walkBack(d, mac); keepGoing(d, mac); openEnded(d, mac); holding(d, mac); yesterday(d, mac); playing(d)
    forget(); paths()
    result("work"); forget()
}

/// Whether there is a call, and what asking costs.
func calls() {
    var t = 0.0, on = false, asked = 0, waiting: [() -> Void] = []
    let c = Calls(ask: { asked += 1; t += 0.0003; return on }, now: { t }, away: { waiting.append($0) }, back: { $0() })
    func answer() { let w = waiting; waiting = []; w.forEach { $0() } }
    check(c.known, nil, "not known before the Mac has answered"); check(c.known, nil, "still not"); check(waiting.count, 1, "asked once, away from the main thread"); answer(); check(c.known, false, "no call")
    for _ in 0..<50 { _ = c.known }; check(asked, 1, "fifty looks in a moment are one question")
    on = true; t += 1.5; check(c.known, false, "the old answer while it is asked again"); answer(); check(c.known, true, "a call"); t += 1.5; _ = c.known; on = false; answer(); check(c.known, false, "and it is over")
    t += 60; check(c.known, nil, "an old answer is none"); answer(); check(c.known, false, "until there is a new one")
    var slow = 0; let s = Calls(ask: { slow += 1; t += 0.03; return false }, now: { t }, away: { $0() }, back: { $0() })
    let from = t; while t < from + 30 { _ = s.known; t += 0.1 }; check(slow <= 11, true, "a slow question is asked less often, \(slow) times in 30 seconds")
    // Music through a headset that also has a microphone.
    let mic = Calls.Ear(runs: true, hears: true, plays: false), headset = Calls.Ear(runs: true, hears: true, plays: true), speakers = Calls.Ear(runs: true, hears: false, plays: true), idle = Calls.Ear(runs: false, hears: true, plays: false)
    var dug = 0; func recording(_ r: Bool?) -> () -> Bool? { { dug += 1; return r } }
    check(Calls.listening([speakers, idle], recording: recording(true)), false, "music is not a call"); check(Calls.listening([mic], recording: recording(false)), true, "a microphone in use is"); check(dug, 0, "neither needs the slow question")
    check(Calls.listening([headset], recording: recording(false)), false, "music through a headset is not either"); check(Calls.listening([headset], recording: recording(true)), true, "talking through it is"); check(Calls.listening([headset], recording: recording(nil)), true, "and when the Mac cannot say, better quiet")
}

/// When Pip may take the pointer.
func moments() {
    func m(_ asked: Carrier.Moment = .still(1.5), call: Bool? = false, holding: Bool = false, pressed: Double = 9, moved: Double = 9, waited: Double = 1) -> Carrier.Moment {
        Carrier.moment(asked, call: call, holding: holding, pressed: pressed, moved: moved, waited: waited, patience: 20)
    }
    check(m(), .still(0), "a quiet moment"); check(m(pressed: 1), .soon, "a pause in typing is not one"); check(m(holding: true), .soon, "nor a drag"); check(m(moved: 0.1), .soon, "nor a moving mouse"); check(m(moved: 0.4), .still(0), "which has stopped")
    check(m(call: true), .never, "never on a call"); check(m(.soon, call: true), .never, "however it looks"); check(m(call: nil), .soon, "and not before that is known"); check(m(waited: 21), .never, "it does not wait forever"); check(m(.soon, waited: 21), .never, "for anything"); check(m(.never), .never, "nor when it is over")
    check(m(.still(5), pressed: 4), .soon, "somewhere that could be work, it takes longer"); check(m(.still(5), moved: 2), .soon, "without a hand on the mouse"); check(m(.still(5), pressed: 6, moved: 6), .still(0), "and then")
}

/// Which places are asked about.
func places() {
    func usual(_ a: String) -> Bool { Focus.place(at: "https://" + a).map { Focus.often($0.id) } ?? false }
    func id(_ a: String) -> String? { Focus.place(at: "https://" + a)?.id }
    for a in ["www.youtube.com/watch?v=1", "youtube.com/shorts/abc", "x.com/home", "twitter.com/home", "threads.net/@a", "old.reddit.com/r/all", "nytimes.com/games/wordle", "www.nytimes.com/crosswords", "linkedin.com/games/queens", "crazygames.com", "amazon.co.uk/dp/1", "www.amazon.de", "m.ebay.com/x", "sports.yahoo.com/nfl", "character.ai/chat", "tv.apple.com/show", "hbomax.com", "play.max.com", "polymarket.com/event/a", "discord.com/channels/1", "nypost.com", "dailymail.co.uk"] { check(usual(a), true, "asks about \(a)") }
    for a in ["linkedin.com/feed", "www.linkedin.com/jobs/view/1", "nytimes.com/2026/12/24/business/a.html", "wsj.com", "bloomberg.com", "mail.google.com", "docs.google.com/document", "app.slack.com/client", "teams.microsoft.com", "zoom.us/j/1", "music.youtube.com", "studio.youtube.com", "open.spotify.com",
              "us-east-1.console.aws.amazon.com/ec2", "sellercentral.amazon.com", "read.amazon.com", "kdp.amazon.com", "ads.tiktok.com", "business.facebook.com", "adsmanager.facebook.com", "developers.facebook.com", "ads.x.com", "developer.x.com", "business.instagram.com", "create.roblox.com", "finance.yahoo.com", "store.google.com", "stackoverflow.com/questions/1", "canvas.school.edu", "messages.example.com", "notx.com"] { check(usual(a), false, "leaves \(a) alone") }
    check(id("www.reddit.com/r/swift/comments/1abc/a_question/"), "site:reddit.com#answer", "one thread is an answer"); check(usual("reddit.com/r/swift/comments/1abc/a/"), false, "and fine"); check(usual("reddit.com/r/swift"), true, "the feed is not")
    check(Focus.site("youtube.com/shorts").name, "YouTube Shorts", "by its own name"); check(Focus.place(at: "https://example.com/youtube.com/shorts")?.id, "site:example.com", "only the real one"); check(Focus.place(at: "https://nytimes.com/gamesmanship")?.id, "site:nytimes.com", "a whole word")
    for g in Focus.groups { for s in g.sites { check(Focus.site(s).name.contains(".") && s != "character.ai", false, "\(s) has a name"); check(Focus.place(at: "https://" + s).map(\.id), "site:" + s, "\(s) is found as itself") } }
    check(Set(Focus.groups.flatMap(\.sites)).count, Focus.groups.flatMap(\.sites).count, "nothing is listed twice")
    // Apps, by what they say they are.
    let social = "public.app-category.social-networking", game = "public.app-category.board-games", play = "public.app-category.entertainment"
    for (a, k) in [("com.hnc.Discord", social), ("com.apple.MobileSMS", social), ("com.example.game", game), ("org.whispersystems.signal-desktop", ""), ("com.netflix.Netflix", play), ("com.apple.news", "public.app-category.news")] { check(Focus.offDuty(a, kind: k), true, "asks about \(a)") }
    for (a, k) in [("com.tinyspeck.slackmacgap", "public.app-category.business"), ("com.microsoft.teams2", social), ("us.zoom.xos", social), ("com.apple.FaceTime", social), ("com.apple.PhotoBooth", play), ("com.Roblox.RobloxStudio", game), ("com.linkedin.LinkedIn", social), ("com.apple.dt.Xcode", "public.app-category.developer-tools"), ("com.spotify.client", "public.app-category.music")] { check(Focus.offDuty(a, kind: k), false, "leaves \(a) alone") }
    // Blocking goes by every name a site has, but only those.
    let id2 = "local.simpletimer.tests.block", bd = UserDefaults(suiteName: id2)!; bd.removePersistentDomain(forName: id2); let b = Blocker(defaults: bd); b.looks = false
    check(Blocker.read("twitter.com, amazon.co.uk, dailymail.co.uk"), ["twitter.com", "amazon.co.uk", "dailymail.co.uk"], "what you typed is what is blocked")
    b.set(["twitter.com"]); check(b.match("https://x.com/home"), "twitter.com", "X under its new name"); b.set(["x.com"]); check(b.match("https://mobile.twitter.com"), "x.com", "and its old one"); check(b.match("https://max.com"), nil, "nothing else"); bd.removePersistentDomain(forName: id2)
}

/// Which browsers can say where you are. Made up here, because the real ones are nobody's business.
func browsers() {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("browsers-\(getpid())"); defer { try? FileManager.default.removeItem(at: folder) }
    func make(_ name: String, web: Bool = true, words: String?) -> URL {
        let app = folder.appendingPathComponent(name + ".app"), res = app.appendingPathComponent("Contents/Resources")
        try! FileManager.default.createDirectory(at: res, withIntermediateDirectories: true)
        var info: [String: Any] = ["CFBundleIdentifier": "test." + name, "CFBundlePackageType": "APPL"]
        if web { info["CFBundleURLTypes"] = [["CFBundleURLSchemes": ["http", "https"]]] }
        if let words { info["OSAScriptingDefinition"] = "scripting.sdef"; try! words.write(to: res.appendingPathComponent("scripting.sdef"), atomically: true, encoding: .utf8) }
        try! PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: app.appendingPathComponent("Contents/Info.plist"))
        return app
    }
    let chrome = #"<property name="active tab" code="acTa"/><class name="tab" code="CrTb"/><property name="URL" code="URL "/>"#, safari = #"<property code="cTab"/><class code="bTab"/><property name="URL" code="pURL"/>"#
    check(Browser.kind("test.new", at: make("new", words: chrome)), .reads(.chrome), "a new browser of Chrome's kind"); check(Browser.kind("test.orion", at: make("orion", words: safari)), .reads(.safari), "and one of Safari's")
    check(Browser.kind("test.fox", at: make("fox", words: nil)), .silent, "one with no words for it is left alone"); check(Browser.kind("com.google.Chrome", at: make("bare", words: "<dictionary/>")), .silent, "also a known one that dropped them")
    check(Browser.kind("test.editor", at: make("editor", web: false, words: chrome)), .other, "anything else is just an app"); check(Browser.kind("com.google.Chrome", at: nil), .reads(.chrome), "a known one that cannot be looked into is trusted")
    // The one browser every Mac has.
    if let real = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Safari") { check(Browser.kind("com.apple.Safari", at: real), .reads(.safari), "Safari on this Mac") }
}

/// Fair asking: one question for one place, and yes means yes.
func watching() {
    let name = "local.simpletimer.tests.watch", fd = UserDefaults(suiteName: name)!; fd.removePersistentDomain(forName: name); defer { fd.removePersistentDomain(forName: name); Focus.off = []; Focus.added = [] }
    let f = Focus(defaults: fd); var t = 100.0, sight = Focus.Sight.nothing, asked = 0, day = Date(timeIntervalSince1970: 1_800_000_000)
    f.now = { t }; f.date = { day }; f.on = true; f.see = { asked += 1; $0(sight) }
    func at(_ site: String) { let p = Focus.place(at: "https://" + site)!; sight = .at(p, usual: Focus.often(p.id), nil) }
    func app(_ id: String, _ name: String) { sight = .at(.init(id: id, name: name), usual: Focus.often(id), nil) }
    func pass(_ s: Double) { for _ in 0..<Int((s / 1.5).rounded(.up)) { f.look(); t += 1.5 }; f.look() }
    func asks() -> String? { if case .asking(let p) = f.state { p.name } else { nil } }
    func away() -> String? { if case .away(let p) = f.state { p.name } else { nil } }
    f.begin()
    at("docs.google.com/x"); pass(9); at("discord.com/channels"); pass(5); check(asks(), "Discord", "asks once"); f.answer(true); pass(60); check(f.state, .fine, "yes is yes")
    app("com.hnc.Discord", "Discord"); pass(60); check(f.state, .fine, "for the app as well, it is one place"); f.begin(); pass(60); check(f.state, .fine, "and in the next session"); check(f.drifts, 0, "that was not drifting")
    at("x.com/home"); pass(5); f.answer(true); at("twitter.com/home"); pass(60); check(f.state, .fine, "the old address too")
    at("youtube.com/watch?v=lecture"); pass(5); check(asks(), "YouTube", "a lecture is asked about once"); f.answer(true); pass(3000); check(f.state, .fine, "and stays fine for as long as it takes")
    at("youtube.com/shorts/a"); pass(5); check(asks(), "YouTube Shorts", "Shorts are another matter"); at("docs.google.com/x"); pass(2); check(f.state, .fine, "leaving is an answer")
    day += 86400; f.begin(); at("discord.com/channels"); pass(5); check(asks(), "Discord", "tomorrow it is asked again"); at("docs.google.com"); pass(3)
    // An answer on Reddit, and then the rest of Reddit.
    at("reddit.com/r/swift/comments/1/how/"); pass(300); check(f.state, .fine, "reading an answer is work"); at("reddit.com/r/all"); pass(5); check(asks(), "Reddit", "the feed is asked about"); at("reddit.com/r/all/comments/2/cat/"); pass(5); check(asks(), "Reddit", "and what you open from it"); f.answer(true); pass(60); check(f.state, .fine, "unless it is for work")
    do { // The menu can say it about the page you are on, and means the site.
        let mn = name + ".mark", md = UserDefaults(suiteName: mn)!, one = Focus.place(at: "https://reddit.com/r/swift/comments/9/how/")!; md.removePersistentDomain(forName: mn); defer { md.removePersistentDomain(forName: mn) }
        let g = Focus(defaults: md); g.mark(one); check(g.distractions, ["site:reddit.com": "Reddit"], "not for work, all of it"); check(g.isMarked(one.id), true, "and the menu knows"); g.unmark(one.id); check(g.distractions, [:], "allowed again"); check(g.isExcused("site:reddit.com"), true, "all of it")
    }
    // "No" is for the app and the site, and can be taken back.
    app("net.whatsapp.WhatsApp", "WhatsApp"); pass(5); f.answer(false); check(away(), "WhatsApp", "no takes you back"); at("docs.google.com"); pass(2); check(f.state, .fine, "back"); at("web.whatsapp.com"); pass(5); check(away(), "WhatsApp", "the site counts too, without asking"); f.excuse(.init(id: "site:web.whatsapp.com", name: "WhatsApp")); pass(60); check(f.state, .fine, "this is for work after all, for the rest of the day")
    check(f.isMarked("net.whatsapp.WhatsApp"), true, "still on your list"); f.unmark("site:web.whatsapp.com"); check(f.distractions, [:], "until you take it off")
    // Never on a call, and nothing is asked of a Mac that has not answered.
    at("instagram.com"); pass(5); check(asks(), "Instagram", "asked"); Calls.pretend = true; pass(2); check(f.state, .fine, "a call takes the question back"); let n = asked; pass(60); check(asked, n, "and nobody looks during it"); check(f.state, .fine, "or minds"); Calls.pretend = false; at("docs.google.com"); pass(3)
    sight = .nothing; pass(60); check(f.state, .fine, "the lock screen means nothing"); check(f.place?.name, "docs.google.com", "and changes nothing")
    // Browsers that may not answer: one that may does not hide it.
    var told = 0; f.onBlocked = { told += 1 }
    f.heard("a", denied: true); f.heard("b", denied: false); check(f.blocked, true, "one browser is kept from answering"); f.heard("b", denied: false); f.heard("a", denied: true); check(told, 1, "said once"); f.heard("a", denied: false); check(f.blocked, false, "allowed after all"); check(told, 2, "and that once")
    // What an earlier version wrote down.
    fd.set(["site:twitter.com": "X"], forKey: "focus.places"); fd.set(["site:threads.net"], forKey: "focus.off"); let g = Focus(defaults: fd)
    check(g.isMarked("site:x.com"), true, "a place you said no to under its old name"); check(Focus.often("site:threads.com"), false, "and one you switched off")
    // A slow browser is waited for, and what it says too late is not used.
    g.on = true; g.now = { t }; var later: ((Focus.Sight) -> Void)?, looks = 0; g.see = { looks += 1; later = $0 }; g.begin(); g.watch(true); g.look(); g.look(); check(looks, 1, "one question at a time")
    g.watch(false); later?(.at(Focus.site("instagram.com"), usual: true, nil)); check(g.place, nil, "an answer after the timer ended is not used")
}

/// Counting up and going on past the end, with the clocks in hand.
func counting() {
    let name = "local.simpletimer.tests.count", cd = UserDefaults(suiteName: name)!; cd.removePersistentDomain(forName: name); defer { cd.removePersistentDomain(forName: name) }
    var t = 5000.0, asleep = 0.0; let base = Date(timeIntervalSince1970: 1_800_000_000)
    func make() -> TimerModel { let m = TimerModel(defaults: cd); m.ticks = Ticks(now: { t + asleep }, awake: { t }, date: { base.addingTimeInterval(t + asleep) }); return m }
    var m = make(), ends = 0; m.onFinish = { ends += 1 }
    func pass(_ s: Double) { t += s; m.refresh() }
    m.start(1500, remember: false, open: true)
    check(m.displayText, "0:00", "starts at nothing"); check(m.fraction, 0, "with an empty bar"); pass(7); check(m.displayText, "0:07", "the first minute in seconds"); pass(53); check(m.displayText, "1 min", "then in minutes"); pass(690); check(m.displayText, "12 min", "that have gone by"); check(m.fraction, 0.5, "the bar fills")
    pass(1500); check(m.fraction, 1, "and stays full"); check(m.displayText, "37 min", "while it goes on"); check(m.finished, false, "with no end"); check(ends, 0, "and no alarm"); check(m.lastDuration, 0, "it is not your usual time")
    m.togglePause(); let was = m.worked; pass(600); check(m.worked, was, "a pause is a pause"); check(m.running, false, "really"); m.togglePause(); pass(60); check(m.worked, was + 60, "and on")
    // Quit and opened again.
    m.save(); t += 200; m = make(); m.onFinish = { ends += 1 }; check(m.restore(), true, "it is still there"); check(m.worked, was + 60, "time away is not work"); check(m.open && m.running, true, "and goes on"); pass(60); check(m.worked, was + 120, "from there")
    m.save(); let shut = base.addingTimeInterval(t + asleep); t += 4000; m = make(); m.onFinish = { ends += 1 }; _ = m.restore(); check(m.finished && m.calm, true, "closed for long, it ended"); check(ends, 1, "told once"); check(m.endedAt, shut, "back then"); check(m.worked, was + 120, "with what there was"); check(m.rings, false, "and does not ring"); m.reset()
    // The Mac is shut.
    ends = 0; m.start(1500, remember: false, open: true); pass(700); asleep += 300; m.refresh(); check(m.running, true, "a walk to the next room"); check(m.worked, 700, "is not work"); pass(100); asleep += 30000; m.refresh(); check(m.finished && m.calm, true, "a night ends it"); check(m.worked, 800, "with what there was"); check(m.late, true, "long ago"); m.reset()
    // Going on past the end.
    ends = 0; m.start(1500); pass(1500); check(m.rings, true, "time is up"); check(ends, 1, "once"); pass(20); check(m.sinceEnd, 20, "twenty seconds ago"); m.goOn(here: true); check(m.over && m.running, true, "it goes on"); check(m.worked, 1520, "and you never stopped"); check(m.displayText, "+1 min", "counting from the end"); check(m.fraction, 1, "with a full bar"); pass(340); check(m.displayText, "+6 min", "up"); check(m.worked, 1860, "all of it worked")
    m.stop(idle: 60); check(m.worked, 1800, "without the minute nobody was there"); check(m.calm && m.finished, true, "stopped quietly"); check(ends, 1, "and never rings again"); m.goOn(); check(m.over, true, "on after all"); check(m.displayText, "+5 min", "from where it was"); m.stop(idle: 9999); check(m.worked, 1500, "never less than the session itself"); m.reset()
    m.start(1500); pass(1500); pass(300); m.goOn(here: true); check(m.worked, 1500, "back after five minutes counts from now"); m.reset()
    m.start(1500); pass(1500); pass(10); m.goOn(for: 300); check(m.displayText, "5 min", "five more minutes"); check(m.open, false, "with an end"); pass(300); check(m.rings, true, "which rings"); check(m.worked, 1800, "and it is one stretch"); m.goOn(here: true); pass(60); check(m.displayText, "+1 min", "and on from there"); m.reset()
    m.start(1500, open: true); pass(600); m.add(300); check(m.open, false, "+5 gives it an end"); check(m.displayText, "5 min", "five minutes away"); pass(300); check(m.worked, 900, "and it all counts"); m.reset()
    // The clock is set back an hour in the middle of the end.
    m.start(60); t += 70; m.refresh(); check(abs(m.sinceEnd - 10) < 0.1, true, "it ended ten seconds ago"); m.reset()
    m.start(1500); m.reset(); check(m.open || m.over || m.calm, false, "nothing is left over")
}

/// "open" as a time.
func openWord() {
    for s in ["open", "Open", "go", "count up", "countup", "stopwatch", "open ended"] { check(understand(s), .open, "“\(s)” counts up"); check(isTime(s), false, "but is not a length") }
    for s in ["open 25", "go on", "opening", "count", "up"] { check(understand(s) == .open, false, "“\(s)” does not") }
    let name = "local.simpletimer.tests.open", od = UserDefaults(suiteName: name)!; od.removePersistentDomain(forName: name); defer { od.removePersistentDomain(forName: name) }
    let g = Game(defaults: od); g.setLabels([Label(name: "School", icon: "school"), Label(name: "Projects", icon: "tower")])
    func split(_ s: String) -> String? { splitAim(s, g).map { "\($0.time)|\($0.aim)" } }
    check(split("open outline the essay"), "open|outline the essay", "a goal without a time"); check(split("count up reading"), "open|reading", "the other way to say it"); check(split("open the case file"), "|open the case file", "something to open is a goal"); check(split("go over school notes in 40 min"), "in 40 min|go over school notes", "and “go” starts plenty of them"); check(split("25 go over notes"), "25|go over notes", "with the time in front"); check(split("open school"), nil, "a label is not a goal"); check(split("open"), nil, "nor is nothing")
    check(spoken(.open), "Counts up until you stop", "says what it does")
}

/// When a break ends, when you drift and when a blocked page was opened: Pip comes at a good moment or not at all.
func walkBack(_ d: AppDelegate, _ mac: Played) {
    let hands = mac.hands, c = d.carrier, was = Stage.moves
    Stage.moves = false // Pip is there at once instead of walking over; the way itself is checked in AppTests
    defer { Stage.moves = was; Spot.quit = { $0.isTerminated }; d.pipTakesPointer = true }
    d.setFocus(true)
    /// Works in a document for a while, then a break, spent somewhere.
    func breakEnds(at place: String?, using: Bool = false, _ during: () -> Void = {}) {
        c.leave(); if d.model.hasTimer { d.resetTimer() }
        hands.pressed = 100; hands.moved = 100; hands.holding = false; hands.puts = 0; Calls.pretend = false; Spot.quit = { _ in false }; mac.typing = false
        mac.at("docs.google.com/essay"); d.startTimer(1500); mac.pass(60)
        d.begin("5 min break"); check(d.game.onBreak, true, "a break")
        if let place { mac.at(place) }
        mac.pass(280); during(); mac.typing = using; mac.pass(20.5, using: using)
        check(d.model.finished, true, "the break is over")
    }
    func came() -> Bool { c.step != .none && c.step != .wait }

    breakEnds(at: "youtube.com/watch"); check(c.step, .wait, "the alarm has its moment first"); mac.pass(2); check(came(), true, "then Pip walks you back"); check(hands.puts, 1, "with the pointer")
    breakEnds(at: nil); mac.pass(30); check(c.step, .none, "back at the essay already: Pip stays home"); check(hands.puts, 0, "and the pointer is yours")
    breakEnds(at: "docs.google.com/another"); mac.pass(30); check(hands.puts, 0, "another document is work as well")
    // Somewhere else you had worked before the break.
    c.leave(); d.resetTimer(); mac.at("canvas.school.edu/1"); d.startTimer(1500); mac.pass(20); mac.at("docs.google.com/essay"); mac.pass(20); d.begin("5 min break"); mac.at("canvas.school.edu/2"); mac.pass(330); check(hands.puts, 0, "and so is everything you had open in the session")
    breakEnds(at: "youtube.com/watch", using: true); mac.pass(10, using: true); check(c.step, .wait, "typing a comment: Pip waits"); check(hands.puts, 0, "with empty hands"); mac.typing = false; mac.pass(1); check(hands.puts, 0, "a pause is not the end of a word"); mac.pass(1.5); check(hands.puts, 1, "but this is")
    breakEnds(at: "youtube.com/watch", using: true); mac.pass(30, using: true); check(c.step, .none, "still typing after twenty seconds: never mind"); mac.typing = false; mac.pass(60); check(hands.puts, 0, "for good")
    breakEnds(at: "youtube.com/watch") { hands.holding = true }; mac.pass(5); check(hands.puts, 0, "dragging something"); hands.holding = false; mac.pass(1); check(hands.puts, 1, "and let go of it")
    breakEnds(at: "youtube.com/watch") { Calls.pretend = true }; mac.pass(1); Calls.pretend = false; mac.pass(30); check(hands.puts, 0, "on a call, and not right after it either")
    breakEnds(at: "youtube.com/watch") { Spot.quit = { _ in true } }; mac.pass(30); check(c.step, .none, "the work app was quit"); check(hands.puts, 0, "so there is nowhere to go")
    breakEnds(at: "someblog.com/post"); mac.pass(2); check(hands.puts, 1, "a page left open while you were away from the Mac"); breakEnds(at: "someblog.com/post", using: true); mac.typing = false; mac.pass(3.5); check(hands.puts, 0, "a page you are busy with could be work: only once you have clearly stopped"); mac.pass(2.5); check(hands.puts, 1, "now")
    breakEnds(at: "youtube.com/watch", using: true); mac.typing = false; mac.at("docs.google.com/essay"); mac.pass(30); check(hands.puts, 0, "walked back by yourself while Pip was waiting")
    breakEnds(at: "youtube.com/watch"); mac.sight = .nothing; mac.pass(30); check(c.step, .none, "a locked screen"); check(hands.puts, 0, "is left alone")
    // Done, or the next timer, in the first second.
    breakEnds(at: "youtube.com/watch"); d.stopAlarm(); mac.pass(30); check(hands.puts, 0, "Done means you know"); breakEnds(at: "youtube.com/watch"); d.startTimer(600); mac.pass(3); check(hands.puts, 0, "so does a new timer"); breakEnds(at: "youtube.com/watch"); d.snooze(); check(d.game.onBreak, true, "five more minutes of break is still a break"); check(d.model.displayText, "5 min", "five of them"); mac.pass(200); check(hands.puts, 0, "and nobody comes"); check(d.view.question, nil, "or asks"); mac.pass(105); check(hands.puts, 1, "until it is over")
    // The Mac slept through the end.
    c.leave(); d.resetTimer(); hands.puts = 0; mac.at("docs.google.com/essay"); d.startTimer(1500); mac.pass(60); d.begin("5 min break"); mac.at("youtube.com/watch"); mac.pass(60); mac.sleep(300); check(d.model.finished, true, "over while the Mac was shut"); mac.pass(60); check(hands.puts, 0, "an hour or a minute late, Pip does not come"); mac.at("docs.google.com/essay")
    d.stopAlarm(); d.startTimer(1500); mac.pass(60); d.begin("5 min break"); mac.at("youtube.com/watch"); mac.pass(60); mac.sleep(9000); mac.pass(30); check(hands.puts, 0, "nor hours later"); check(d.model.hasTimer, false, "and nothing rings")
    // A break long after the work.
    d.startTimer(1500); mac.at("docs.google.com/essay"); mac.pass(60); d.resetTimer(); mac.pass(3000); mac.at("youtube.com/watch"); d.begin("5 min break"); mac.pass(330); check(hands.puts, 0, "a break an hour after the work leads nowhere"); d.stopAlarm()
    d.pipTakesPointer = false; breakEnds(at: "youtube.com/watch"); mac.pass(3); check(came(), true, "without the pointer Pip still comes"); check(hands.puts, 0, "and leaves it where it is"); d.pipTakesPointer = true
    d.setFocus(false); breakEnds(at: "youtube.com/watch"); mac.pass(30); check(c.step, .none, "switched off, nobody comes"); d.setFocus(true)

    // Drifting off while the timer runs.
    func drift(using: Bool = false) { c.leave(); d.resetTimer(); d.focus.forget(); hands.pressed = 100; hands.moved = 100; hands.puts = 0; Calls.pretend = false; mac.typing = false; Spot.quit = { _ in false }; mac.at("docs.google.com/essay"); d.startTimer(1500); mac.pass(20); mac.at("youtube.com/watch"); mac.typing = using; mac.pass(17, using: using) }
    drift(); check(d.model.held, true, "the time waits"); check(hands.puts, 1, "and Pip fetches you")
    drift(using: true); check(c.step, .wait, "not in the middle of a word"); mac.at("docs.google.com/essay"); mac.pass(2, using: true); check(d.model.running, true, "back by yourself"); mac.typing = false; mac.pass(30); check(hands.puts, 0, "and Pip has nothing left to do")
    drift(using: true); d.resetTimer(); mac.typing = false; mac.pass(30); check(hands.puts, 0, "ending the timer calls Pip off"); check(c.step, .none, "at once")
    drift(using: true); d.begin("5 min break"); mac.typing = false; mac.pass(30); check(hands.puts, 0, "so does a break"); d.resetTimer()
    drift(using: true); d.togglePause(); check(d.model.running, true, "carrying on by hand"); mac.typing = false; mac.pass(30); check(hands.puts, 0, "is an answer too"); check(d.focus.state, .fine, "for today")
    drift(using: true); mac.pass(70, using: true); check(c.step, .none, "a minute of typing and Pip gives up"); check(d.model.held, true, "though the time still waits")
    drift(using: true); Calls.pretend = true; mac.typing = false; mac.pass(3); Calls.pretend = false; mac.pass(20); check(hands.puts, 0, "a call calls it off")
    // A blocked page.
    drift(); mac.at("docs.google.com/essay"); mac.pass(3); c.leave(); hands.puts = 0; mac.pass(20); d.caught("Instagram"); mac.pass(1); check(hands.puts, 1, "a blocked page takes you back"); c.leave()
    d.begin("5 min break"); hands.puts = 0; d.caught("Instagram"); mac.pass(3); check(hands.puts, 0, "but a break is yours"); d.resetTimer(); c.leave()
    d.setFocus(false)

    // On the way, picture by picture. What was true when Pip set out can be over before Pip has the pointer.
    d.setFocus(true); Stage.moves = true; defer { d.setFocus(false) }
    guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
    func fly(_ s: Double, until step: Carrier.Step? = nil) { for _ in 0..<Int(s * 60) where c.step != step { mac.time += 1 / 60; hands.moved += 1 / 60; hands.pressed += 1 / 60; c.fly(1 / 60) } }
    func out(_ before: () -> Void = {}) { c.leave(); fly(5, until: Carrier.Step.none); hands.place = NSPoint(x: 300, y: 300); breakEnds(at: "youtube.com/watch"); mac.pass(2); check(c.step, .reach, "on the way"); fly(0.05); before(); fly(3, until: .carry) }
    out(); check(c.step, .carry, "takes hold"); fly(3, until: .tell); check(c.step, .tell, "gets there"); check(hands.puts > 20, true, "smoothly")
    out { Calls.pretend = true }; check(c.step, .none, "a call that comes in on the way: Pip goes home"); check(hands.puts, 0, "is left alone")
    out { d.stopAlarm() }; check(c.step, .none, "Done, on the way: Pip goes home"); check(hands.puts, 0, "and the pointer stays")
    out { mac.at("docs.google.com/essay"); mac.time += 0.6 }; check(c.step, .none, "back by yourself, on the way: Pip goes home"); check(hands.puts, 0, "with nothing to fetch")
    out(); fly(0.1); Calls.pretend = true; let held = hands.puts; fly(0.5); check(hands.puts, held, "a call with the pointer in hand: lets go at once")
    out(); fly(0.1); hands.holding = true; let had = hands.puts; fly(0.5); check(hands.puts, had, "any button does it"); hands.holding = false
    out(); fly(0.1); mac.time += 600; let then = hands.puts; fly(0.5); check(hands.puts, then, "the screen was off in between: never mind")
    c.leave(); fly(5, until: Carrier.Step.none); check(c.step, .none, "home again"); d.stopAlarm(); Calls.pretend = false
    for t in [CGEventType.keyDown, .flagsChanged, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel] { check(RealHands.presses.contains(t), true, "a hand: \(t.rawValue)") }
    check(RealHands.moves.contains(.otherMouseDragged), true, "a drag with the wheel")
}

/// Time is up and you are in the middle of it.
func keepGoing(_ d: AppDelegate, _ mac: Played) {
    // The decision by itself.
    func a(_ since: Double, idle: Double, rang: Bool = false, drifting: Bool = false, pointing: Bool = false, call: Bool? = false) -> AppDelegate.After { AppDelegate.after(since: since, idle: idle, rang: rang, drifting: drifting, pointing: pointing, call: call) }
    check(a(5, idle: 1), .wait, "a moment to press Done"); check(a(21, idle: 1), .goOn, "working right on"); check(a(21, idle: 15), .wait, "thinking"); check(a(31, idle: 40), .ring, "nobody heard it"); check(a(31, idle: 40, rang: true), .wait, "one more time, not two"); check(a(31, idle: 20), .wait, "someone did, so it does not ring again"); check(a(31, idle: 40, call: true), .wait, "not into a call")
    check(a(40, idle: 1, drifting: true), .wait, "a video is not work"); check(a(40, idle: 1, pointing: true), .wait, "about to press something"); check(a(200, idle: 1), .enough, "after two minutes it is no news")

    let m = d.model, v = d.view!, g = d.game, hands = mac.hands
    var before = 0; var rings: Int { d.sounds.rang - before }
    func fresh(_ typed: String, for s: Double, using: Bool = true) { d.carrier.leave(); if m.hasTimer { d.resetTimer() }; g.onBreak = false; Calls.pretend = false; hands.pressed = 100; hands.moved = 100; mac.typing = false; mac.at("docs.google.com/essay"); check(d.begin(typed), true, typed); before = d.sounds.rang; mac.pass(s, using: using) }
    func words() -> String { v.shownText }
    for focus in [false, true] {
        d.setFocus(focus)
        let n = g.sessions.count
        fresh("25", for: 1500); check(m.rings, true, "time is up"); check(words(), "Time's up", "said once"); check(rings, 1, "and heard once"); check(g.sessions.count, n + 1, "it is built")
        mac.pass(25, using: true); check(m.over, true, "still typing: it goes on"); check(words(), "+1 min", "counting up"); check(d.view.ask, nil, "asking nothing"); check(rings, 1, "without another ring")
        mac.pass(1175, using: true); check(words(), "+20 min", "for as long as you like"); check(g.sessions.count, n + 1, "one session"); check(rings, 1, "and nobody says a word")
        d.stopped(); check(words(), "45 min", "what it came to"); check(m.rings, false, "quietly"); check(g.sessions.count, n + 1, "one building"); check(g.sessions.last!.seconds, 2700, "bigger"); check(rings, 1, "no alarm"); check(v.wayOn, "Break", "and a break is next"); d.ended(false); check(d.resting, true, "taken"); check(g.sessions.last!.seconds, 2700, "and nothing is counted twice"); d.resetTimer(); check(g.sessions.count, n + 1, "or built twice")
    }
    // Got up without stopping it.
    d.setFocus(false)
    fresh("25", for: 1525); check(m.over, true, "going on"); mac.pass(300, using: true); mac.pass(301); check(m.calm, true, "five minutes without a hand on the Mac end it"); check(g.sessions.last!.seconds, 1825, "at the last key"); check(rings, 1, "quietly"); check(words(), "30 min", "and it says what counted"); d.stopAlarm(); check(m.hasTimer, false, "Done clears it")
    fresh("25", for: 1525); mac.pass(100, using: true); mac.sleep(3000); mac.pass(2); check(m.hasTimer, false, "the Mac was shut"); check(d.today.note?.hasPrefix("Stopped at"), true, "and it says when: \(d.today.note ?? "")"); check(g.sessions.last!.seconds, 1625, "with what there was")
    // Said out loud, from the menu: then it is up to you.
    fresh("25", for: 1500, using: false); check(d.canGoOn, true, "in the menu"); d.keepGoing(); check(m.over, true, "at once"); mac.pass(1200); check(m.running, true, "reading on paper, twenty minutes"); d.stopped(); check(g.sessions.last!.seconds, 2700, "all counted"); d.keepGoing(); check(words(), "+20 min", "even after stopping"); mac.pass(60, using: true); d.stopped(); check(g.sessions.last!.seconds, 2760, "it is the same one"); d.stopAlarm()
    // Drifting off afterwards.
    d.setFocus(true); d.focus.forget()
    fresh("25", for: 1525); mac.pass(300, using: true); mac.at("youtube.com/watch"); mac.pass(6, using: true); check(v.question, nil, "a video after the end is not asked about"); mac.pass(12, using: true); check(m.calm, true, "it ends the extra time"); check(abs(g.sessions.last!.seconds - 1825) <= 1, true, "where you left: \(g.sessions.last!.seconds)"); hands.puts = 0; mac.pass(60); check(hands.puts, 0, "and nobody fetches you"); d.stopAlarm()
    fresh("25", for: 1498); mac.at("youtube.com/watch"); mac.pass(130, using: true); check(m.over, false, "a video right at the end is no work"); check(m.rings, true, "it waits for an answer"); d.stopAlarm()
    // Nobody there at all.
    d.setFocus(false); fresh("25", for: 1500, using: false); mac.pass(28); check(rings, 1, "once"); mac.pass(10); check(rings, 2, "and once more, for someone in the next room"); mac.pass(600); check(rings, 2, "never a third time"); check(m.rings, true, "it is still there to see"); d.stopAlarm()
    fresh("25", for: 1500, using: false); mac.pass(15); hands.pressed = 0; mac.pass(100); check(rings, 1, "someone was there, so it does not ring again"); d.stopAlarm()
    // Something to finish.
    fresh("25 outline the essay", for: 1500); check(words(), "Did you finish?", "the question"); mac.pass(25, using: true); check(m.over, true, "working right on is an answer"); check(v.aim, "Outline the essay", "to the same thing"); mac.pass(275, using: true); let n = g.sessions.count; d.reached(); check(g.sessions.count, n, "one building"); check(g.sessions.last!.seconds, 1800, "with the extra in it"); check(g.sessions.last!.flag, true, "and a flag"); check(d.aims.records.last?.spent, 1800, "it took that long"); check(d.aims.records.last?.done, true, "and got done")
    fresh("25 outline the essay", for: 1500, using: false); d.ended(false); d.ended(false); check(m.displayText, "10 min", "ten more"); mac.pass(600); check(g.sessions.last!.seconds, 2100, "another round makes it bigger too"); d.reached(); check(g.sessions.last!.seconds, 2100, "once"); check(d.aims.records.last?.spent, 2100, "all told")
    fresh("25 outline the essay", for: 1525); mac.pass(60, using: true); mac.pass(301); check(words(), "Did you finish?", "left while going on: the question is there when you are back"); check(rings, 1, "without a sound"); d.ended(true); check(d.aims.records.last?.done, true, "and can be answered")
    // Five more minutes.
    let k = g.sessions.count; fresh("25", for: 1500, using: false); d.snooze(); check(m.displayText, "5 min", "five more"); mac.pass(300); check(m.rings, true, "and it rings"); check(g.sessions.count, k + 1, "one session"); check(g.sessions.last!.seconds, 1800, "of thirty minutes"); d.stopAlarm()
    fresh("8", for: 480, using: false); check(g.sessions.count, k + 1, "eight minutes build nothing"); d.snooze(); mac.pass(300); check(g.sessions.count, k + 2, "with five more they do"); check(g.sessions.last!.seconds, 780, "all of it"); d.stopAlarm()
    fresh("3", for: 180); mac.pass(130, using: true); check(m.over, false, "tea does not go on"); check(rings, 1, "and does not ring at someone who is there"); d.stopAlarm()
    // Quit in the middle of the extra time.
    fresh("25", for: 1525); mac.pass(275, using: true); let c = g.sessions.count, again = AppDelegate(); check(again.model.restore(), true, "kept"); check(again.defaults.double(forKey: "saved.standing"), g.sessions.last!.at.timeIntervalSince1970, "and which building it belongs to"); again.model.reset(); m.save(); d.stopped(); check(g.sessions.count, c, "still one"); d.stopAlarm()
    // Taken away in Today while it goes on.
    fresh("25", for: 1525); g.remove(g.sessions.last!); let left = g.sessions.count; mac.pass(300, using: true); d.stopped(); check(g.sessions.count, left, "what you removed stays removed"); if m.hasTimer { d.stopAlarm() }
    // A new timer right out of it.
    fresh("25", for: 1525); mac.pass(275, using: true); d.begin("10"); check(g.sessions.last!.seconds, 1800, "starting the next one counts it"); check(m.over, false, "and starts clean"); mac.pass(600); check(g.sessions.last!.seconds, 600, "with a building of its own"); d.stopAlarm()
}

/// A time without an end.
func openEnded(_ d: AppDelegate, _ mac: Played) {
    let m = d.model, v = d.view!, g = d.game
    d.setFocus(true); d.focus.forget(); mac.at("docs.google.com/essay"); mac.typing = false
    m.reset(); m.start(2700); m.reset()
    check(d.describe("open"), "Counts up until you stop", "says so while you type"); check(d.explains("open"), true, "and means it"); check(d.describe("open outline the essay"), "Open: outline the essay", "with a goal")
    let n = g.sessions.count
    check(d.begin("open"), true, "open"); check(m.open, true, "counts up"); check(m.lastDuration, 2700, "your usual time stays"); mac.pass(1350, using: true); check(v.shownText, "22 min", "the time so far"); check(abs(m.fraction - 0.5) < 0.01, true, "half of your usual one"); check(g.sessions.count, n, "nothing is built yet")
    mac.at("youtube.com/watch"); mac.pass(5); check(v.question, "YouTube", "Pip looks after it like any other"); mac.pass(13); check(m.held, true, "and it waits"); let w = m.worked; mac.pass(100); check(m.worked, w, "while you are away"); d.carrier.leave(); mac.at("docs.google.com/essay"); mac.pass(3); check(m.running, true, "back")
    mac.pass(1332, using: true); check(d.view.shownControls, ["pause.fill", "checkmark"], "pause, and that is it"); d.stopped(); check(g.sessions.count, n + 1, "one session"); check(abs(g.sessions.last!.seconds - 2700) < 6, true, "as long as it was"); check(v.shownText, "45 min", "it says so"); d.stopAlarm()
    d.begin("open"); mac.pass(120, using: true); d.stopped(); check(m.hasTimer, false, "two minutes just end"); check(g.sessions.count, n + 1, "and build nothing")
    let school = g.labels.first { $0.name == "School" } ?? g.labels[1]
    d.begin("open \(school.name)"); check(m.open, true, "with a label"); check(g.label, school, "that one"); d.resetTimer(); d.begin("\(school.name) open"); check(m.open, true, "either way round"); d.resetTimer(); d.begin("work open"); check(m.open, true, "a plain word too"); check(g.label.name, "Work", "with its label"); d.resetTimer()
    d.begin("open break"); check(m.open && d.resting, true, "a break without an end"); mac.pass(1200); d.endTimer(); check(g.sessions.count, n + 1, "is not a session"); check(m.hasTimer, false, "and just ends")
    d.begin("open outline the essay"); check(d.aims.now?.text, "Outline the essay", "with something to finish"); mac.pass(1200, using: true); d.reached(); check(g.sessions.last?.flag, true, "it plants its flag"); check(d.aims.records.last?.guess, 0, "without a guess"); let pace = d.aims.pace; check(d.aims.pace, pace, "so it says nothing about your guesses"); check(d.today.story(of: g.now()).contains { $0.more.contains("guessed 0") }, false, "and Today does not make one up")
    d.begin("open"); mac.pass(700, using: true); check(d.begin("+5"), true, "five more and then it is over"); check(m.displayText, "5 min", "from now"); mac.pass(300, using: true); check(m.rings, true, "it rings"); check(g.sessions.last!.seconds, 1000, "with all of it"); d.stopAlarm()
    d.begin("open"); d.addTime(60, scrolling: true); check(m.open, true, "scrolling has nothing to change"); mac.pass(700, using: true); d.endTimer(); check(g.sessions.last!.seconds, 700, "ended from the menu it counts as well"); d.stopAlarm()
    d.setFocus(false)
}

/// One line for what came to mind, and getting it back.
func holding(_ d: AppDelegate, _ mac: Played) {
    // Keeping them.
    let name = "local.simpletimer.tests.thoughts", td = UserDefaults(suiteName: name)!; td.removePersistentDomain(forName: name); defer { td.removePersistentDomain(forName: name) }
    let k = Thoughts(defaults: td)
    check(k.hold("  buy   milk\n"), true, "a thought"); check(k.all.map(\.text), ["Buy milk"], "tidied"); check(k.hold("   "), false, "nothing is not one"); k.hold(String(repeating: "word ", count: 200)); check(k.all[1].text.count, Thoughts.long, "a page is cut"); check(Thoughts(defaults: td).all, k.all, "remembered")
    k.handed([k.all[0]]); check(k.waiting.count, 1, "given back once"); check(Thoughts(defaults: td).waiting.count, 1, "also after a restart"); k.clear(k.all[0]); check(k.all.count, 1, "cleared"); k.clearAll(); check(td.object(forKey: "thoughts") == nil, true, "nothing is left behind")
    for i in 0..<70 { k.hold("thought \(i)"); if i < 20 { k.handed(k.all) } }; check(k.all.count, 60, "seen ones make room"); check(k.all.last?.text, "Thought 69", "for new ones"); k.clearAll(); for i in 0..<70 { k.hold("thought \(i)") }; check(k.all.count, 70, "but none you have not seen is ever lost"); k.clearAll()
    let timer = NSRect(x: 1000, y: 700, width: 230, height: 96), area = NSRect(x: 0, y: 0, width: 1440, height: 900), size = NSSize(width: 268, height: 120)
    check(Tray.place(size, by: timer, in: area), NSRect(x: 981, y: 572, width: 268, height: 120), "under the timer"); check(Tray.place(size, by: NSRect(x: 1198, y: 12, width: 230, height: 96), in: area), NSRect(x: 1164, y: 116, width: 268, height: 120), "or over it, and on the screen")

    let m = d.model, v = d.view!, p = d.panel!, t = d.thoughts, press: (Selector) -> Void = { _ = v.control(v.field, textView: NSTextView(), doCommandBy: $0) }
    let back = #selector(NSResponder.insertNewline(_:)), esc = #selector(NSResponder.cancelOperation(_:))
    func key() -> NSWindow? { PaperWindows.key }
    func typed(_ s: String) { v.field.stringValue = s; v.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification)) }
    d.carrier.leave(); if m.hasTimer { d.resetTimer() }; d.game.onBreak = false; d.setFocus(false); mac.typing = false; t.clearAll()
    var copied: [String] = []; d.tray.copy = { copied.append($0) }

    // In another app, with a timer running.
    d.startTimer(1500); mac.pass(60); check(key(), nil, "your app has the keyboard")
    HotKeys.press(6); check(key() === p, true, "the shortcut takes it"); check(v.field.currentEditor() != nil, true, "ready to type"); check(v.field.placeholderAttributedString?.string, "Hold a thought", "says what for"); check(v.shownNote.over, "24 min", "the time is still there"); check(v.shownNote.under, "You get it back at the end", "and what happens to it"); check(m.running, true, "and still runs")
    check(p.onStopKey(), false, "keys are for typing"); typed("call the bank"); mac.pass(5); check(v.field.stringValue, "call the bank", "time going by leaves it alone"); check(v.shownNote.under, "You get it back at the end", "it is not read as a time")
    press(back); check(t.all.map(\.text), ["Call the bank"], "Return keeps it"); check(key(), nil, "and the keyboard is back in your app"); check(p.canBecomeKey, false, "for good"); check(v.holding, false, "the line is gone"); check(v.shownText, "24 min", "and the time is back"); check(p.isVisible, true, "where it was"); check(m.displayText, "24 min", "nothing happened to the timer")
    HotKeys.press(6); typed("never mind"); press(esc); check(t.all.count, 1, "Esc forgets it"); check(key(), nil, "and gives the keyboard back too")
    HotKeys.press(6); press(back); check(t.all.count, 1, "an empty line is nothing"); HotKeys.press(6); typed("ask Ana"); HotKeys.press(6); check(t.all.last?.text, "Ask Ana", "the same keys put it away as well"); check(key(), nil, "with the keyboard")
    HotKeys.press(6); typed("half a thou"); p.orderOut(nil); p.orderFrontRegardless(); check(t.all.last?.text, "Half a thou", "clicking somewhere else loses nothing"); check(v.holding, false, "and closes it")
    // Up and down belong to the text here, and a click does not pause.
    HotKeys.press(6); typed("12"); check(v.control(v.field, textView: NSTextView(), doCommandBy: #selector(NSResponder.moveUp(_:))), false, "up is not a minute more"); check(v.field.stringValue, "12", "in a thought"); press(esc)
    // The timer hidden.
    d.hideTimer(); HotKeys.press(6); check(p.isVisible, true, "it comes for the thought"); press(esc); check(p.isVisible, false, "and goes again"); d.toggleVisible()
    // In one of our own windows, in the middle of something.
    d.today.show(takeFocus: true); let w = d.today.window!; check(key() === w, true, "Today has the keyboard"); let f = NSTextField(); w.contentView!.addSubview(f); w.makeFirstResponder(f); f.stringValue = "half"
    HotKeys.press(6); check(key() === p, true, "a thought"); typed("in between"); press(back); check(key() === w, true, "back in Today"); check(f.currentEditor() != nil, true, "in the same field"); check(f.stringValue, "half", "with what was there"); f.removeFromSuperview(); w.close()
    // Half a time typed on the timer itself.
    d.focusInput(); typed("45 mi"); HotKeys.press(6); check(v.field.stringValue, "", "an empty line"); typed("one more"); press(back); check(v.field.stringValue, "45 mi", "and the half time is there again"); check(key() === p, true, "still typing"); check(v.field.currentEditor() != nil, true, "in the field"); check(v.holding, false, "a time"); press(esc); check(key(), nil, "until you are done"); check(m.running, true, "and the timer never noticed")

    // Handed back when the session ends.
    check(d.tray.panel == nil, true, "nothing is shown while you work"); let n = t.waiting.count; check(n, 5, "five are waiting"); mac.pass(1440); check(m.rings, true, "time is up"); check(d.tray.panel != nil, true, "here they are"); check(d.tray.shown.count, n, "all of them"); check(d.tray.panel!.canBecomeKey, false, "without taking the keyboard"); check(key(), nil, "which stays in your app")
    func buttons(_ v: NSView) -> [SoftButton] { ((v as? SoftButton).map { [$0] } ?? []) + v.subviews.flatMap(buttons) }
    func hit(_ what: String) { buttons(d.tray.panel!.contentView!).first { ($0.toolTip ?? $0.title) == what }?.fire() }
    check(buttons(d.tray.panel!.contentView!).filter { $0.toolTip == "Copy" }.count, 4, "four at a time"); hit("Copy"); check(copied, ["Call the bank"], "copies"); check(t.all.count, n, "and keeps"); hit("Clear"); check(t.all.count, n - 1, "clears"); check(d.tray.shown.first?.text, "Ask Ana", "and the next one moves up")
    let was = p.frame.origin; p.setFrameOrigin(NSPoint(x: was.x - 200, y: was.y - 60)); check(d.tray.panel!.frame.midX < was.x, true, "it moves with the timer"); p.setFrameOrigin(was)
    d.stopAlarm(); check(d.tray.panel != nil, true, "Done stops the alarm, not the list"); hit("Later"); check(d.tray.panel == nil, true, "Later puts it away"); check(t.waiting, [], "given back"); check(t.all.count, n - 1, "and still in the menu")
    let menu = NSMenu(); d.menuNeedsUpdate(menu); let held = menu.items.first { $0.title == "Thoughts" }?.submenu; check(held?.items.first?.title, "One more", "the newest on top"); check(held?.items.last?.title, "Clear All", "and a way to be rid of them"); check(menu.items.contains { $0.title == "Hold a Thought…" }, true, "next to how to add one"); _ = (held!.items[0].submenu!.items[1]).target?.perform(held!.items[0].submenu!.items[1].action); check(t.all.count, n - 2, "cleared from there")
    d.startTimer(1500); mac.pass(1500); check(d.tray.panel == nil, true, "nothing new, nothing shown"); d.stopAlarm()
    // At a break, when going on, and when the time runs out in the middle of one.
    t.clearAll(); d.startTimer(1500); HotKeys.press(6); typed("stretch"); press(back); mac.pass(700); d.begin("5 min break"); check(d.tray.shown.map(\.text), ["Stretch"], "a break hands them back"); mac.pass(100); check(d.tray.panel != nil, true, "for as long as it lasts"); d.startTimer(1500); check(d.tray.panel == nil, true, "the next session puts them away"); check(t.waiting, [], "seen")
    HotKeys.press(6); typed("the end is near"); mac.pass(1500); check(m.rings, true, "time is up in the middle of a thought"); check(v.field.stringValue, "the end is near", "which is not lost"); check(v.holding && key() === p, true, "or interrupted"); check(v.shownNote.over, "Time's up", "but it does say so"); mac.pass(30, using: true); check(m.over, false, "nor does typing it count as going on"); press(back); check(v.shownText, "Time's up", "then it shows"); check(key(), nil, "with the keyboard where it was")
    check(d.tray.panel == nil, true, "this one came after the list"); mac.pass(3, using: true); check(m.over, true, "working on"); mac.pass(60, using: true); d.stopped(); check(d.tray.shown.map(\.text), ["The end is near"], "so it is given back at the real end"); d.stopAlarm(); d.tray.tuck()
    HotKeys.press(6); check(v.shownNote.under, "It waits in the menu", "with no timer it says where it goes"); typed("no timer"); press(back); check(t.all.last?.text, "No timer", "kept"); check(m.hasTimer, false, "nothing starts")
    d.startTimer(1500); d.setFocus(true); d.focus.forget(); mac.at("docs.google.com/a"); mac.pass(20); mac.at("youtube.com/watch"); mac.hands.puts = 0; mac.pass(12); HotKeys.press(6); mac.pass(20); check(mac.hands.puts, 0, "Pip leaves the pointer alone while you write one"); check(d.carrier.step, .wait, "waiting its turn"); press(esc); mac.pass(2); check(d.carrier.step, .reach, "and then comes"); d.carrier.leave(); d.setFocus(false)
    t.clearAll(); d.tray.hide(); d.resetTimer()
    // The time runs out in the middle of typing the next one: what is typed stays, and so does the keyboard.
    d.resetTimer(); PaperWindows.key = nil; let built = d.game.sessions.count, rung = d.sounds.rang
    d.startTimer(1500); mac.pass(1495); d.focusInput(); typed("30 ess"); mac.pass(8, using: true)
    check(d.game.sessions.count, built + 1, "it counts"); check(v.field.stringValue, "30 ess", "and the words are still there"); check(v.field.currentEditor() != nil, true, "ready for the next letter"); check(key() === p, true, "in the same place"); check(p.onStopKey(), false, "Return is for what you typed")
    check(d.sounds.rang, rung, "no alarm at someone who is there"); typed("30 essay"); press(back); check(d.model.total, 1800, "and off it goes"); check(key(), nil, "with the keyboard back"); d.resetTimer()
    d.startTimer(1500); mac.pass(1400); d.focusInput(); typed("30 ess"); mac.pass(110); check(d.model.finished, true, "left open and gone: the time is up"); check(d.sounds.rang > rung, true, "and it rings"); d.stopAlarm()
    HotKeys.press(6); typed("on the way out"); d.applicationWillTerminate(Notification(name: NSApplication.willTerminateNotification)); check(t.all.last?.text, "On the way out", "nor does quitting")
}

/// What was not finished yesterday.
func yesterday(_ d: AppDelegate, _ mac: Played) {
    let m = d.model, v = d.view!, p = d.panel!, a = d.aims, g = d.game, clock = g.now, press: (Selector) -> Void = { _ = v.control(v.field, textView: NSTextView(), doCommandBy: $0) }
    let back = #selector(NSResponder.insertNewline(_:)), esc = #selector(NSResponder.cancelOperation(_:))
    func typed(_ s: String) { v.field.stringValue = s; v.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification)) }
    func pale() -> String? { v.field.placeholderAttributedString?.string }
    defer { g.now = clock; d.defaults.removeObject(forKey: "aims"); d.defaults.removeObject(forKey: "aims.offered"); a.load() }
    let noon = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: Date())!, day = 86400.0
    /// What was set out to do: how long ago, and whether it got done. A day later it is asked about.
    func before(_ list: [(ago: Double, text: String, guess: Double, done: Bool)]) {
        if m.hasTimer { d.resetTimer() }; d.dropOffer(); g.onBreak = false
        d.defaults.removeObject(forKey: "aims.offered"); g.now = { noon }
        d.defaults.set(list.map { ["at": noon.addingTimeInterval(-$0.ago * day).timeIntervalSince1970, "text": $0.text, "guess": $0.guess, "spent": 900.0, "done": $0.done] as [String: Any] }, forKey: "aims"); a.load()
    }
    before([(1.1, "Problem set 4", 1500, true), (1, "Outline the essay", 2700, false)])
    check(pale() != "Outline the essay", true, "at rest it is not there"); d.focusInput(); check(pale(), "Outline the essay", "where you type a time"); check(v.shownNote.under, "Pick up yesterday’s goal? 45 min", "says where it comes from"); press(back); check(a.now?.text, "Outline the essay", "Return takes it"); check(m.displayText, "45 min", "for as long as it was meant to take"); check(PaperWindows.key, nil, "and you are back in your app"); d.resetTimer()
    d.focusInput(); check(pale() == "Outline the essay", false, "it is offered once"); press(esc)
    before([(1, "Outline the essay", 2700, false)]); d.focusInput(); typed("1"); check(v.shownNote.under.hasPrefix("1 min"), true, "typing over it is just typing"); typed(""); check(pale(), "Outline the essay", "taking that back brings it back"); typed("10"); press(back); check(a.now, nil, "something else was started"); check(m.displayText, "10 min", "as typed"); d.resetTimer(); d.focusInput(); check(pale() == "Outline the essay", false, "and that was that"); press(esc)
    before([(1, "Outline the essay", 2700, false)]); d.focusInput(); press(esc); d.focusInput(); check(pale() == "Outline the essay", false, "Esc is a no"); press(esc)
    before([(1, "Outline the essay", 2700, false)]); d.focusInput(); p.orderOut(nil); p.orderFrontRegardless(); d.focusInput(); check(pale() == "Outline the essay", false, "so is clicking away"); press(esc)
    for (what, list) in [("done since", [(1.0, "Outline the essay", 2700.0, false), (0.1, "outline the essay", 2700, true)]), ("picked up today", [(1, "Outline the essay", 2700, false), (0.1, "Outline the essay", 2700, false)]), ("from two days ago", [(2, "Outline the essay", 2700, false)]), ("finished", [(1, "Outline the essay", 2700, true)])] {
        before(list); check(d.offer() == nil, true, "nothing to offer when it was \(what)")
    }
    before([(1, "Outline the essay", 0, false)]); check(d.offer().map(d.length), d.model.lastDuration >= 600 ? d.model.lastDuration : 1500, "an open one takes your usual time"); d.dropOffer()
    // In Today.
    func entry() -> TimeEntry? { func find(_ v: NSView) -> TimeEntry? { v as? TimeEntry ?? v.subviews.lazy.compactMap(find).first }; return d.today.window?.contentView.flatMap(find) }
    d.today.window?.close(); before([(1, "Outline the essay", 2700, false)]); d.today.show(takeFocus: false); check(entry()?.field.placeholderString, "Outline the essay", "Today offers it too"); d.today.refresh(); check(entry()?.field.placeholderString, "Outline the essay", "and still does when it is drawn again"); entry()?.submit(); check(a.now?.text, "Outline the essay", "Start takes it"); check(m.displayText, "45 min", "with its time"); d.resetTimer()
    d.today.window?.close(); before([(1, "Outline the essay", 2700, false)]); d.today.show(takeFocus: false); d.today.window!.close(); d.today.show(takeFocus: false); check(entry()?.field.placeholderString == "Outline the essay", false, "closing the window is a no"); d.today.window!.close()
}

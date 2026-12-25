import AppKit

// What can be checked without opening a window.

func logic() {
    var utc = Calendar(identifier: .gregorian); utc.timeZone = .gmt
    let noon = Date(timeIntervalSince1970: 1_800_014_400 - 1_800_014_400.truncatingRemainder(dividingBy: 86400) + 43200)
    let runs: [(String, Double)] = [
        ("10min", 600), ("54min and 2sec", 3242), ("54min 2sec", 3242), ("54 minutes and 2 seconds", 3242), ("54m2s", 3242), ("54 min, 2 sec", 3242),
        ("25", 1500), ("1:30", 90), ("1:00:05", 3605), (":45", 45), ("1h30", 5400), ("1h 5m", 3900), ("1h5m10s", 3910), ("90s", 90), ("90 seconds", 90),
        ("2 hrs", 7200), ("0.5", 30), (".5 hr", 1800), ("1.5h", 5400), ("1,5 hours", 5400), ("10 min", 600), ("10 MIN.", 600), ("9999", 86400),
        ("5m30", 330), ("5 min 30", 330), ("1 hour 20", 4800), ("1 30", 90), ("5 30 sec", 330), ("1 20 min", 4800), ("1:30 hours", 5400), ("1:30h", 5400), ("1:30 min", 90),
        ("5'30\"", 330), ("5’", 300), ("30\"", 30), ("10-minute", 600), ("a 10 minute timer", 600), ("set a timer for 10 minutes please", 600), ("in 20 mins", 1200),
        ("half an hour", 1800), ("half hour", 1800), ("a half hour", 1800), ("an hour", 3600), ("a minute", 60), ("hour", 3600), ("an hour and a half", 5400), ("one hour and a half", 5400),
        ("1 and a half hours", 5400), ("two and a half minutes", 150), ("2 1/2 minutes", 150), ("2½ min", 150), ("1/2 hour", 1800), ("3/4 hour", 2700), ("quarter hour", 900),
        ("a quarter of an hour", 900), ("three quarters of an hour", 2700), ("hour and a quarter", 4500), ("one half hour", 1800), ("an hour and 10 minutes", 4200), ("a minute and a half", 90),
        ("ten", 600), ("twenty five minutes", 1500), ("twenty-five", 1500), ("fortyfive min", 2700), ("one hundred seconds", 100), ("ninety seconds", 90), ("one hour thirty", 5400), ("one hundred twenty", 7200),
        ("a couple of minutes", 120), ("a few minutes", 180), ("5 mintues", 300), ("5 minuets", 300), ("30 secnds", 30), ("2 huors", 7200), ("10 mins!", 600), ("1 day", 86400),
        ("pomodoro", 1500), ("2 pomodoros".replacingOccurrences(of: "pomodoros", with: "pomo"), 3000), ("tea", 240), ("power nap", 1200), ("  7  ", 420), ("0:05", 5), ("1hr & 5 min", 3900), ("fifteen", 900), ("3 min n 5 sec", 185),
    ]
    for (text, want) in runs { check(understand(text, now: noon, calendar: utc).flatMap { if case .run(let s, _) = $0 { s } else { nil } }, want, "understand \(text)") }
    let ends: [(String, Double)] = [
        ("3pm", 10800), ("3:45 PM", 13500), ("345pm", 13500), ("3.45pm", 13500), ("until 11am", 82800), ("12am", 43200), ("@12:30pm", 1800), ("until 3", 10800), ("at 3:30", 12600), ("till 15:30", 12600), ("by 1 p.m.", 3600),
        ("midnight", 43200), ("until noon", 86400), ("half past 1", 5400), ("quarter to 2", 6300), ("10 past 3 pm", 11400), ("quarter to 1", 2700), ("4 o'clock", 14400), ("set timer until 2pm", 7200), ("ends at 2", 7200), ("5 to 12", 42900),
    ]
    for (text, want) in ends { check(understand(text, now: noon, calendar: utc), .until(want), "until \(text)") }
    for (text, want) in [("+5", 300), ("-2", -120), ("+30s", 30), ("5 more minutes", 300), ("add 10 min", 600), ("- 1 min", -60)] as [(String, Double)] { check(understand(text), .add(want), "add \(text)") }
    for text in ["", " ", "abc", "0", "1:2:3:4", "h", "1..2", "nan", "inf", "0:00", "5x", "banana", "13pm", "3:75pm", "0am", "5 5 5", "1:75", "and", "a", "a timer", "min 5 sec", "until", "10 bananas", "5/0", "🍕", "::", "10 sec 5"] {
        check(understand(text, now: noon, calendar: utc), nil, "reject '\(text)'")
    }
    check(understand("54min and 2sec"), .run(3242, exact: true), "seconds asked for"); check(understand("54 min"), .run(3240, exact: false), "no seconds")
    check(spoken(3242), "54 min 2 sec", "spoken"); check(spoken(3600), "1 hr", "spoken"); check(spoken(Request.add(-60)), "take off 1 min", "spoken")
    // The game, on a made-up calendar.
    store.removePersistentDomain(forName: "x")
    for k in store.dictionaryRepresentation().keys where k.hasPrefix("game.") { store.removeObject(forKey: k) }
    let g = Game(defaults: store, calendar: utc)
    g.setLabels([Label(name: "Recruiting", icon: "bank"), Label(name: "School", icon: "school"), Label(name: "Personal", icon: "home")])
    var clockNow = noon; g.now = { clockNow }
    check(g.size, .light, "starts light"); check(g.finish(worked: 300) == nil, true, "too short to count")
    g.label = g.labels[0]
    check(g.finish(worked: 1500)?.icon, "bank", "IB builds a bank"); check(g.goalMet, false, "one of two"); check(g.streak, 0, "no streak yet")
    clockNow += 13 * 3600 // 1 in the morning is still today
    _ = g.finish(worked: 600); check(g.today.count, 2, "late night counts"); check(g.goalMet, true, "goal met"); check(g.streak, 1, "streak")
    clockNow += 12 * 3600; check(g.today.count, 0, "new day"); check(g.streak, 1, "yesterday still counts"); g.size = .medium
    g.onBreak = true; check(g.finish(worked: 1500) == nil, true, "breaks build nothing"); g.onBreak = false
    for _ in 0..<4 { _ = g.finish(worked: 1500) }
    check(g.streak, 2, "two days"); check(g.week.map(\.mark).suffix(3), [.none, .met, .met], "week")
    g.remove(g.today.last!); check(g.goalMet, false, "removing one")
    let g2 = Game(defaults: store, calendar: utc); g2.now = { clockNow }
    check(g2.sessions, g.sessions, "sessions are kept"); check(g2.size, .medium, "size is kept"); check(g2.label.name, "Recruiting", "label is kept")
    clockNow += 3 * 86400; check(g.streak, 0, "a gap ends it"); check(g.size, .medium, "size carries over")
    g.addLabel("Case Club"); g.addLabel("Five"); g.addLabel("case club"); check(g.labels.count, 5, "own labels, no doubles")
    g.addLabel("Climbing", icon: "gym"); check(g.labels.last, Label(name: "Climbing", icon: "gym"), "with the building picked"); g.setIcon(g.labels.last!, "studio"); check(g.labels.last!.icon, "studio", "and a new one")
    check(Game(defaults: store, calendar: utc).labels.last!.icon, "studio", "kept"); g.removeLabel(g.labels.last!)
    for (i, _) in Game.buildings { check(Icon.image(i).size.width > 0, true, "a picture of \(i)") }
    for (text, icon, rest) in [("45 min school", "school", 2700), ("25 for IB prep", "bank", 1500), ("ib recruiting 1h 30", "bank", 5400), ("30 min case club", "hall", 1800), ("1:30 #school", "school", 90), ("half an hour of homework", "school", 1800), ("study an hour and a half", "school", 5400), ("54min and 2sec for ib", "bank", 3242)] as [(String, String, Double)] {
        let p = g.purpose(in: text); var i = ""; if case .label(let l)? = p?.0 { i = l.icon }
        check(i, icon, "label in \(text)"); check(p.flatMap { understand($0.rest) }?.seconds, rest, "time in \(text)")
    }
    check(g.purpose(in: "10 min break")?.0, .rest, "break"); check(g.purpose(in: "10 min break").flatMap { understand($0.rest) }?.seconds, 600, "break time")
    check(g.purpose(in: "school until 3pm").flatMap { understand($0.rest, now: noon, calendar: utc) }, .until(10800), "label with an end time")
    for (t, time, aim) in [("25 outline the essay", "25", "outline the essay"), ("outline the essay in 40 min", "in 40 min", "outline the essay"), ("25 min set up the model", "25 min", "set up the model"),
                           ("finish the outline", "", "finish the outline"), ("plan the day", "", "plan the day"), ("two page summary", "", "two page summary"), ("read chapter 3", "", "read chapter 3"), ("3 practice problems", "", "3 practice problems"),
                           ("1h 30m write the memo", "1h 30m", "write the memo"), ("45 min finish IB technicals set", "45 min", "finish IB technicals set"), ("draft email until 3pm", "until 3pm", "draft email")] {
        let r = splitAim(t, g); check(r?.time ?? "none", time, "time in \(t)"); check(r?.aim ?? "none", aim, "goal in \(t)")
    }
    // The number that belongs to the words stays with them, and the one that is a time is taken, wherever it stands.
    for (t, time, aim) in [("read chapter 3 30 min", "30 min", "read chapter 3"), ("pset 4 for 45 min", "for 45 min", "pset 4"), ("study for midterm for 45", "for 45", "study for midterm"), ("deep work 90", "90", "deep work"), ("econ 101 45 min", "45 min", "econ 101"),
                           ("section 2.3 25 min", "25 min", "section 2.3"), ("read pages 20 to 40 in 30 min", "in 30 min", "read pages 20 to 40"), ("write 500 words in 25", "in 25", "write 500 words"), ("write 500 words", "", "write 500 words"),
                           ("20 pushups", "", "20 pushups"), ("50 problems", "", "50 problems"), ("2025 taxes", "", "2025 taxes"), ("3D model", "", "3D model"), ("10-K analysis 45", "45", "10-K analysis"), ("day 3 of the plan", "", "day 3 of the plan"),
                           ("read chapter 30", "", "read chapter 30"), ("finish essay by 5", "by 5", "finish essay"), ("finish essay before 5pm", "5pm", "finish essay"), ("25: outline the essay", "25", "outline the essay"),
                           ("25 - outline the essay", "25", "outline the essay"), ("outline the essay, 25 min", "25 min", "outline the essay"), ("25 break down the case", "25", "break down the case"),
                           ("make 10 slides", "", "make 10 slides"), ("10 slides 45", "45", "10 slides"), ("10 applications 90 min", "90 min", "10 applications"), ("second draft", "", "second draft"), ("last minute prep", "", "last minute prep"), ("write meeting minutes", "", "write meeting minutes"),
                           ("hw 3", "", "hw 3"), ("PR 482 30", "30", "PR 482"), ("• outline the essay", "", "outline the essay")] {
        let r = splitAim(t, g); check(r?.time ?? "none", time, "time in \(t)"); check(r?.aim ?? "none", aim, "goal in \(t)")
    }
    for (t, seconds) in [("20 min nap", 1200.0), ("nap 20", 1200), ("3 min tea", 180), ("eggs 7 min", 420), ("2 pomodoros", 3000), ("nap", 1200)] { check(understand(t)?.seconds, seconds, "time in \(t)") }
    for t in ["another 10", "another 10 minutes", "extend by 10", "10 minutes longer"] { check(understand(t), .add(600), "more in \(t)") }
    for t in ["from 2 to 4", "day 3", "3d"] { check(understand(t) == nil, true, "no length in \(t)") }
    for (t, seconds) in [("half past two", 9000.0), ("until two thirty", 9000), ("until 2 30", 9000), ("ten to three", 10200), ("three o'clock", 10800)] { check(understand(t, now: noon, calendar: utc)?.seconds, seconds, "time in \(t)") }
    // Digits of other keyboards are digits, and nothing to fall over.
    for (t, seconds) in [("３pm", 10800.0), ("until ٣", 10800), ("２５", 1500), ("१० to 3", 10200)] { check(understand(t, now: noon, calendar: utc)?.seconds, seconds, "time in \(t)") }
    for t in ["百pm", "until ²", "1️⃣ to 3", "until 3\u{301}", "½pm"] { _ = understand(t, now: noon, calendar: utc) } // no numbers, and once enough to fall over
    for t in ["25", "45 min school", "45 min school homework", "10 min coffee break", "banana", "54min and 2sec", "twenty five minutes", "until noon", "an hour and a half", "+5", "ib", "25 for IB prep", "5 more minutes", "from 2pm to 4pm", "lunch break 30", "min 5 sec", "min 5 sex"] {
        check(splitAim(t, g)?.aim ?? "none", "none", "no goal in \(t)")
    }
    aims(); deadlines(); weekly(); colors(); paper(); kinds(); personal(); buildings(); townYear(); savedAndDated()
    for t in Theme.allCases { check(Theme.named(t.rawValue), t, "theme kept") }
    check(["glass", "paper", "subtle", "ocean", "starry", "sunset", "lilac", "candy", "nope", nil].map(Theme.named), [.original, .clay, .mono, .tide, .horizon, .horizon, .blossom, .blossom, .original, .original], "old themes find a new home")
    check(g.purpose(in: "ib")?.rest, "", "just a label"); check(g.purpose(in: "five minutes") == nil, true, "a label cannot hide a number"); check(g.purpose(in: "25") == nil, true, "no label")
    for k in store.dictionaryRepresentation().keys where k.hasPrefix("game.") { store.removeObject(forKey: k) }
    let w = TimerModel(defaults: store); w.start(600); w.add(-590); wait(0.3); w.togglePause(); wait(0.3)
    check(w.worked > 0.25 && w.worked < 0.4, true, "skipped and paused time is not work"); w.reset()

    _ = understand("1 min")
    var typical: [Double] = []
    for text in runs.map(\.0) { let t = DispatchTime.now().uptimeNanoseconds; _ = understand(text); typical.append(Double(DispatchTime.now().uptimeNanoseconds - t) / 1e6) }
    print(String(format: "  a normal phrase takes %.2f ms at most", typical.max()!))
    var worst = 0.0
    for text in runs.map(\.0) + [String(repeating: "9", count: 400), String(repeating: "one ", count: 300), String(repeating: ":", count: 300)] {
        let t = DispatchTime.now().uptimeNanoseconds; _ = understand(text); worst = max(worst, Double(DispatchTime.now().uptimeNanoseconds - t) / 1e6)
    }
    print(String(format: "  \(runs.count + ends.count) phrases understood; slowest %.2f ms", worst))
    check(parsePresets("3, 7,7 20 0 5000 x"), [3, 7, 20], "presets"); check(parsePresets("1 2 3 4 5 6 7").count, 6, "six presets")
    check(clock(0), "0:00", "clock"); check(clock(59.2), "1:00", "clock"); check(clock(3661), "1:01:01", "clock")
    check(shortDuration(600), "10m", "short"); check(shortDuration(3600), "1h", "short")
    check(shortDuration(5400), "1h 30m", "short"); check(shortDuration(90), "1:30", "short")

    let m = TimerModel(defaults: store)
    var finishes = 0
    m.onFinish = { finishes += 1 }
    check(m.phase, .input, "starts in input"); check(m.restore(), false, "nothing to restore")
    m.start(600)
    check(m.phase, .timer, "running"); check(m.displayText, "10 min", "minutes")
    m.minutesOnly = false; check(m.displayText, "10:00", "seconds"); m.minutesOnly = true
    m.add(-300); check(m.displayText, "5 min", "minus five"); check(m.total, 600, "total stays")
    m.add(600); check(m.total > 890, true, "total grows")
    m.add(-9999); check(m.remaining, 1, "never below one second")
    m.togglePause(); check(m.running, false, "paused")
    let held = m.remaining; wait(1.2); check(m.remaining, held, "pause holds"); check(finishes, 0, "pause does not finish")
    let again = TimerModel(defaults: store)
    check(again.restore(), true, "restores paused"); check(again.running, false, "still paused")
    m.togglePause(); wait(1.3)
    check(m.phase, .finished, "finished"); check(finishes, 1, "finished once")
    check(store.object(forKey: "saved.end") == nil, true, "nothing saved when finished")
    m.add(-60); check(m.phase, .finished, "minus does nothing when finished")
    m.reset(); check(m.phase, .input, "reset"); check(m.lastDuration, 600, "remembers last")

    // Accuracy: three seconds must take three seconds and tick each one.
    var ticks: [String] = []
    m.onChange = { if ticks.last != m.displayText { ticks.append(m.displayText) } }
    let begun = Date(); m.start(3)
    while m.phase != .finished { wait(0.005) }
    check(abs(Date().timeIntervalSince(begun) - 3) < 0.05, true, "3 seconds took \(Date().timeIntervalSince(begun))")
    check(ticks, ["0:03", "0:02", "0:01", "0:00"], "ticks")

    let now = Date().timeIntervalSince1970
    func saved(_ end: Double) -> TimerModel {
        store.set(100.0, forKey: "saved.total"); store.set(now + end, forKey: "saved.end"); store.removeObject(forKey: "saved.paused")
        let t = TimerModel(defaults: store); _ = t.restore(); return t
    }
    check(saved(50).running, true, "restores running"); check(saved(-20).phase, .finished, "shows a missed alarm")
    check(saved(-20).late, false, "a short while ago still rings"); let old = saved(-700); check(old.phase, .finished, "an old one is not lost"); check(old.late, true, "but does not ring")
    // Quit two minutes into 45 and come back later: two minutes count. The clock itself went on.
    func away(worked: Double, end: Double) -> TimerModel {
        store.set(2700.0, forKey: "saved.total"); store.set(now + end, forKey: "saved.end"); store.set(worked, forKey: "saved.worked"); store.set(true, forKey: "saved.there")
        store.set(now + end - 2700 + worked, forKey: "saved.at"); let t = TimerModel(defaults: store); _ = t.restore(); return t
    }
    check(abs(away(worked: 120, end: 1000).worked - 120) < 1, true, "time away is not work"); check(abs(away(worked: 120, end: -1).worked - 120) < 1, true, "also when it ran out")
    let lost = away(worked: 2400, end: -30000); check(abs(lost.worked - 2400) < 1, true, "forty minutes are kept overnight"); check(abs(lost.endedAt!.timeIntervalSince1970 - (now - 30000)) < 2, true, "and when it ended"); lost.reset()
    backups()
    rewards()
    motions()
    // Which places are which.
    check(Focus.host("https://m.youtube.com/watch?v=1"), "youtube.com", "a video"); check(Focus.host("https://www.docs.google.com/a"), "docs.google.com", "a document"); check(Focus.host("chrome://newtab/"), nil, "a blank tab")
    check(Focus.host("https://notyoutube.com"), "notyoutube.com", "only the real one"); check(Focus.host("https://netflix.com.evil.io/x"), "netflix.com.evil.io", "not a lookalike"); check(Focus.host("https://studio.youtube.com"), "studio.youtube.com", "your own channel")
    check(Focus.site("youtube.com").name, "YouTube", "its name"); check(Focus.site("instagram.com").name, "Instagram", "another"); check(Focus.site("canvas.school.edu").name, "canvas.school.edu", "any other"); check(Focus.often("site:canvas.school.edu"), false, "school is work")
    // The usual places, and changing the list.
    let fd = UserDefaults(suiteName: "local.simpletimer.tests.focus9")!; fd.removePersistentDomain(forName: "local.simpletimer.tests.focus9")
    let f9 = Focus(defaults: fd)
    for id in ["site:reddit.com", "site:amazon.com", "site:espn.com", "com.valvesoftware.steam", "com.apple.MobileSMS"] { check(Focus.often(id), true, "asks about \(id)") }
    check(Focus.host("https://www.amazon.com/dp/1"), "amazon.com", "a shop"); check(Focus.site("news.ycombinator.com").name, "Hacker News", "a name for it")
    f9.set("site:amazon.com", asks: false); check(Focus.often("site:amazon.com"), false, "switched off"); check(Focus(defaults: fd).set("site:amazon.com", asks: true) == (), true, "and on again"); check(Focus.often("site:amazon.com"), true, "on")
    check(Focus.cleanSite(" https://www.Letterboxd.com/films "), "letterboxd.com", "a typed site"); check(Focus.cleanSite("hello"), nil, "not a site")
    f9.set("site:letterboxd.com", asks: true); check(Focus.often("site:letterboxd.com"), true, "one you added"); check(Focus.host("https://m.letterboxd.com/x"), "letterboxd.com", "under its own name")
    _ = Focus(defaults: fd); check(Focus.often("site:letterboxd.com"), true, "kept"); f9.set("site:letterboxd.com", asks: false); check(Focus.often("site:letterboxd.com"), false, "taken off")
    Focus.off = []; Focus.added = []
    for (k, want) in [(Browser.chrome, ["acTa", "URL "]), (.safari, ["cTab", "pURL"])] { let q = k.question.description; check(want.allSatisfy(q.contains), true, "asks \(k) the right thing: \(q)") }

    // Presents, the town, and a day off.
    let gd = UserDefaults(suiteName: "local.simpletimer.tests.game5")!; gd.removePersistentDomain(forName: "local.simpletimer.tests.game5")
    let g5 = Game(defaults: gd), midday = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: Date())!
    func on(_ ago: Int, _ n: Int) { g5.now = { midday.addingTimeInterval(Double(-ago) * 86400) }; g5.size = .light; for _ in 0..<n { _ = g5.finish(worked: 1500) } }
    on(12, 2); check(g5.town.count, 3, "two homes and a landmark")
    gd.removePersistentDomain(forName: "local.simpletimer.tests.game5"); let g6 = Game(defaults: gd)
    func day(_ ago: Int) { g6.now = { midday.addingTimeInterval(Double(-ago) * 86400) }; g6.size = .light; for _ in 0..<2 { _ = g6.finish(worked: 1500) } }
    for a in [9, 8, 7, 5, 4, 3, 2, 1] { day(a) }; g6.now = { midday }; check(g6.streak, 8, "one day off is free")
    gd.removePersistentDomain(forName: "local.simpletimer.tests.game5"); let g7 = Game(defaults: gd)
    for a in [6, 5, 3, 1] { g7.now = { midday.addingTimeInterval(Double(-a) * 86400) }; g7.size = .light; for _ in 0..<2 { _ = g7.finish(worked: 1500) } }; g7.now = { midday }; check(g7.streak, 2, "but not two in a week")
    g7.plantFlag(on: g7.sessions.last!); check(Game(defaults: gd).sessions.last?.flag, true, "flags are remembered"); gd.removePersistentDomain(forName: "local.simpletimer.tests.game5")

    // Sounds: clicks are short and quieter than any alarm, nothing clips, everything ends in silence.
    func peak(_ s: [Double]) -> Double { s.map(abs).max()! }
    /// How long a sound lasts before it is down to 5% of its loudest point, in ms.
    func length(_ s: [Double]) -> Double { let least = peak(s) * 0.05; return Double(s.lastIndex { abs($0) > least }!) / SoundBoard.rate * 1000 }
    func energy(_ s: [Double]) -> Double { s.reduce(0) { $0 + $1 * $1 } }
    let quietest = Alarm.allCases.map { energy(SoundBoard.samples($0)) }.min()!
    for sfx in Sfx.allCases {
        for take in 0..<3 {
            let s = SoundBoard.samples(sfx, take: take)
            check(energy(s) < quietest / (Sfx.moments.contains(sfx) ? 1.2 : 5), true, "\(sfx) is quieter than the alarms"); check(peak(s) > 0.02, true, "\(sfx) can be heard")
            check(length(s) < (Sfx.moments.contains(sfx) ? 1000 : [.reject, .land, .pip].contains(sfx) ? 160 : [.start, .pause].contains(sfx) ? 85 : 60), true, "\(sfx) is only a tap"); check(s.last!, 0, "\(sfx) ends in silence")
        }
    }
    for sfx in Sfx.allCases { // no two takes alike
        let all = (0..<SoundBoard.takes(sfx)).map { SoundBoard.samples(sfx, take: $0) }
        check(Set(all.map { $0.map { Int($0 * 32_767) } }).count, all.count, "\(sfx) never sounds quite the same")
        let loud = all.map(peak); check(loud.max()! / loud.min()! < 1.35, true, "\(sfx) stays about as loud")
    }
    for a in Alarm.allCases {
        let s = SoundBoard.samples(a)
        // The loudest eighth of a second, about how ears hear it. The first jingle was three times as strong as the rest, and 4 s long.
        let window = Int(SoundBoard.rate / 8), loudest = stride(from: 0, to: s.count - window, by: window / 4).map { energy(Array(s[$0..<$0 + window])) / Double(window) }.max()!.squareRoot()
        check(loudest > 0.05 && loudest < 0.13, true, "\(a) can be heard and never startles, \(loudest)"); check(length(s) < 2400, true, "\(a) is over soon"); check(s.last!, 0, "\(a) ends in silence")
    }
    let soundDefaults = UserDefaults(suiteName: "local.simpletimer.tests.sounds")!
    soundDefaults.removePersistentDomain(forName: "local.simpletimer.tests.sounds")
    check(SoundBoard(defaults: soundDefaults).alarm, .chime, "the chime is the first alarm")
    let board = SoundBoard(defaults: soundDefaults); board.alarm = .bowl
    check(SoundBoard(defaults: soundDefaults).alarm, .bowl, "remembers the alarm")
    board.alarm = nil; check(SoundBoard(defaults: soundDefaults).alarm, nil, "remembers no alarm"); check(board.clicksOn, true, "no alarm still clicks")
    board.alarm = .harp; board.clicksOn = false
    check(SoundBoard(defaults: soundDefaults).alarm, .harp, "clicks off keeps the alarm"); check(SoundBoard(defaults: soundDefaults).clicksOn, false, "remembers clicks off")
    soundDefaults.removePersistentDomain(forName: "local.simpletimer.tests.sounds")
    // Years of it, and still quick.
    let yd = UserDefaults(suiteName: "local.simpletimer.tests.years")!; yd.removePersistentDomain(forName: "local.simpletimer.tests.years")
    let start = Date().timeIntervalSince1970
    yd.set((0..<6000).map { ["at": start - Double(6000 - $0) * 4 * 3600, "s": 1500.0, "label": "School", "icon": "school"] as [String: Any] }, forKey: "game.sessions")
    let years = Game(defaults: yd)
    func took(_ what: String, _ most: Double, _ body: () -> Void) { let t = CACurrentMediaTime(); body(); let ms = (CACurrentMediaTime() - t) * 1000; print(String(format: "  %@: %.1f ms", what, ms)); check(ms < most, true, "\(what) is quick") }
    took("6000 sessions, the first look", 400) { _ = years.town.count + years.streak + years.week.count }
    took("and every one after", 60) { _ = years.today.count; _ = years.goalMet; _ = years.streak; _ = years.week.count; _ = years.town.count }
    took("a goal as long as they get", 60) { for s in ["Mond", "Monda", "Monday"] { _ = splitAim("25 outline the history essay for school before the meeting on " + s, years) } }
    took("a pasted page", 300) { _ = splitAim(String(repeating: "outline the essay for school ", count: 200), years); _ = understand(String(repeating: "outline the essay ", count: 200)) }
    yd.removePersistentDomain(forName: "local.simpletimer.tests.years")
    result("logic")
}

/// What the goals remember, without any windows.
func aims() {
    let d = UserDefaults(suiteName: "local.simpletimer.tests.aims")!
    d.removePersistentDomain(forName: "local.simpletimer.tests.aims")
    let a = Aims(defaults: d)
    a.begin("outline the essay", guess: 1500)
    check(a.now?.text ?? "", "Outline the essay", "goal text")
    check(Aims(defaults: d).now == a.now, true, "a goal survives a quit")
    a.again(worked: 1500); check(a.close(done: true, worked: 600)?.spent, 2100, "rounds add up"); check(a.now == nil, true, "goal over")
    a.begin("tiny", guess: 1500); check(a.close(done: false, worked: 60) == nil, true, "a minute was not a try")
    check(a.pace == nil, true, "too early for a pace")
    for _ in 0..<2 { a.begin("more", guess: 1500); a.close(done: true, worked: 2100) }
    check(a.pace, 1.4, "pace"); check(a.likely(1500), 2100, "a truer guess")
    a.begin("dropped", guess: 1500); a.close(done: false, worked: 900)
    let b = Aims(defaults: d); check(b.records.count, 4, "records kept"); check(b.records.filter(\.done).count, 3, "finished")
    d.removePersistentDomain(forName: "local.simpletimer.tests.aims")
}

func deadlines() {
    let suite = "local.simpletimer.tests.dates", d = UserDefaults(suiteName: suite)!
    d.removePersistentDomain(forName: suite)
    let a = Deadlines(defaults: d), c = Calendar.current
    func day(_ n: Int) -> Date { c.date(byAdding: .day, value: n, to: c.startOfDay(for: Date()))! }
    for (t, title, n) in [("final exam in 3 days", "Final exam", 3), ("Case comp in two weeks", "Case comp", 14), ("essay due tomorrow", "Essay", 1), ("in 5 days", "The big day", 5)] {
        let r = a.read(t, label: "School"); check(r?.title ?? "none", title, "title in \(t)"); check(r.map(a.days), n, "days in \(t)")
    }
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US"); f.dateFormat = "MMM d"
    for n in [22, 200] { let t = "superday " + f.string(from: day(n)); check(a.read(t, label: "")?.title ?? "none", "Superday", "title in \(t)"); check(a.read(t, label: "").map(a.days), n, "days in \(t)") }
    a.now = { c.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 23, minute: 50))! } // a Wednesday, almost midnight
    for (t, n) in [("quiz friday", 2), ("quiz tuesday", 6), ("quiz on wed", 7), ("quiz next friday", 9), ("quiz tomorrow", 1), ("quiz tonight", 0)] { check(a.read(t, label: "").map(a.days), n, "days in \(t)"); check(a.read(t, label: "")?.title, "Quiz", "title in \(t)") }
    a.now = Date.init
    check(a.read("finish everything", label: "") == nil, true, "no date, no deadline")
    a.add(.init(title: "Exam", day: day(9), label: "School")); a.add(.init(title: "Superday", day: day(3), label: "IB recruiting")); a.add(.init(title: "Old", day: day(-1), label: "School"))
    check(a.coming.map(\.title), ["Superday", "Exam"], "soonest first, old ones gone"); check(a.next(for: "School")?.title, "Exam", "the one for this work"); check(a.next(for: "Personal")?.title, "Superday", "or the soonest")
    check(a.nudge(a.coming[0]), "Superday is 3 days out. I'm counting.", "nudge"); check(a.line(a.coming[1]), "Exam in 9 days", "line")
    for (name, line) in [("Finals", "Finals are tomorrow"), ("Essay", "Essay is tomorrow"), ("Physics", "Physics is tomorrow"), ("Case comps", "Case comps are tomorrow")] { check(a.line(.init(title: name, day: a.read("x tomorrow", label: "")!.day, label: "")), line, name) }
    check(Deadlines(defaults: d).coming.count, 2, "kept"); a.remove(a.coming[0]); check(a.coming.count, 1, "removed")
    check(Deadlines.sounds("STATS 250 Midterm"), true, "an exam"); check(Deadlines.sounds("Lunch with Alex"), false, "not lunch"); check(Deadlines.sounds("Problem set 4 due"), true, "due")
    d.removePersistentDomain(forName: suite)
}

func town() {
    let cal = Calendar.current
    func at(_ m: Int, _ h: Int) -> Weather { Weather(cal.date(from: DateComponents(year: 2026, month: m, day: 20, hour: h))!) }
    check(at(12, 23).light, .night, "a winter night"); check(at(12, 18).light, .night, "dark by six in December"); check(at(6, 18).light, .day, "but not in June"); check(at(12, 13).light, .day, "noon"); check(at(12, 17).light, .dusk, "sunset"); check(at(1, 12).snow, true, "snow"); check(at(7, 12).snow, false, "no snow in July")
    check(TownScene.piece("bank", seconds: 900, seed: 0).name, "branch", "a short one"); check(TownScene.piece("bank", seconds: 1500, seed: 0).name, "bank", "25 minutes"); check(TownScene.piece("bank", seconds: 2700, seed: 0).name, "hq", "45 minutes")
    let moon = { (y: Int, m: Int, d: Int) in Weather(cal.date(from: DateComponents(year: y, month: m, day: d, hour: 23))!).moon }
    check(abs(moon(2026, 12, 24) - 0.5) < 0.06, true, "a full moon on Christmas Eve 2026"); check(abs(moon(2024, 2, 24) - 0.5) < 0.06, true, "and in February 2024")
    check((1...30).filter { Weather(cal.date(from: DateComponents(year: 2026, month: 4, day: $0, hour: 12))!).rain }.count < 10, true, "some rain in April")
    // No two plots the same, and none ever moves.
    check(Set((0..<200).map { "\(TownScene.plot($0))" }).count, 200, "a plot each")
    let all: [TownScene.Thing] = (0..<41).map { i in let icon = ["bank", "school", "home", "tower", "hall", "lighthouse", "shop", "cabin", "balloon", "wheel", "castle"][i % 11]
        return (icon, i % 4 == 0, i % 11 > 7 ? nil : Session(at: Date(timeIntervalSince1970: Double(i) * 1777), seconds: Double(600 + i * 97), label: "School", icon: icon)) }
    for w in [at(12, 23), at(7, 12)] { for n in TownScene.names(all, w).union(["flag", "boat", "isle", "whale", "blimp", "rocket", "rocket-b", "ship", "car0", "taxi3"]) { check(TownArt.image(n, w) != nil, true, "a picture of \(n)") } }
    let v = TownScene(all, best: 41, size: NSSize(width: 416, height: 420), pip: nil, rising: (icon: "bank", seconds: 2700), fresh: 1)
    v.progress(0.5); v.progress(7); v.show(3); check(v.zoomed, false, "seen whole at first")
}

func backups() {
    let suite = "local.simpletimer.tests.backup", d = UserDefaults(suiteName: suite)!, folder = FileManager.default.temporaryDirectory.appendingPathComponent("backups-\(UUID().uuidString)")
    d.removePersistentDomain(forName: suite)
    let b = Backups(defaults: d, folder: folder), g = Game(defaults: d)
    check(b.keep("2026-01-01"), false, "nothing to keep yet"); check(b.all.isEmpty, true, "no empty copies")
    for _ in 0..<3 { _ = g.finish(worked: 1500) }
    check(b.keep("2026-01-02"), true, "a copy"); check(b.all.first?.sessions, 3, "with three sessions")
    let s = g.sessions[1]; g.remove(s); check(g.sessions.count, 2, "one removed"); g.putBack(s); check(g.sessions[1], s, "and put back where it was"); g.remove(s)
    check(b.keep("2026-01-02"), false, "a copy never shrinks"); check(b.keep("2026-01-03"), true, "the next day has its own")
    check(b.restore(b.all[1]), true, "goes back"); g.load(); check(g.sessions.count, 3, "all three again")
    for i in 10..<30 { _ = b.keep("2026-02-\(i)") }; check(b.all.count, Backups.kept, "two weeks are enough"); check(b.all.first?.day, "2026-02-29", "the newest")
    let l = g.labels[0]; g.removeLabel(l); g.putBack(l, at: 0); check(g.labels[0], l, "a label comes back too")
    try? FileManager.default.removeItem(at: folder); d.removePersistentDomain(forName: suite)
}

/// This week's themes, and keeping them.
func weekly() {
    var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "America/New_York")!
    func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date { c.date(from: DateComponents(year: y, month: m, day: d, hour: h))! }
    func name(_ d: Date) -> String { Weekly.now(d, in: c.timeZone).name }
    check(name(at(2026, 12, 21, 4)), "After dark", "from Monday at four"); check(name(at(2026, 12, 27, 23)), "After dark", "through Sunday"); check(name(at(2026, 12, 28, 3)), "After dark", "and its night")
    check(name(at(2026, 12, 28, 4)), Weekly.year[11].second, "then the month's other one"); check(name(at(2027, 1, 3)), Weekly.year[11].second, "also after New Year"); check(name(at(2027, 1, 4)), Weekly.year[0].first, "January begins with its first Monday"); check(name(at(2026, 11, 30)), Weekly.year[10].first, "a fifth Monday is like the first")
    // Every week for ten years and more, told by the calendar and not by the code: the table, never the same twice in a row, and all of them within a year.
    var monday = at(2020, 1, 6), last = "", seen: [String: Date] = [:], times = 0
    while monday < at(2038, 1, 1) {
        let d = c.dateComponents([.month, .day, .weekday], from: monday), nth = 1 + (d.day! - 1) / 7, month = Weekly.year[d.month! - 1], want = [1, 3, 5].contains(nth) ? month.first : month.second
        check(d.weekday, 2, "a Monday")
        for n in 0..<7 { let day = c.date(byAdding: .day, value: n, to: monday)!; if name(day) != want { check(name(day), want, "the week of \(monday), day \(n)") } }
        check(want != last, true, "\(want) twice in a row, \(monday)"); if let s = seen[want] { check(monday.timeIntervalSince(s) < 367 * 86400, true, "\(want) within a year") }
        seen[want] = monday; last = want; times += 1; monday = c.date(byAdding: .day, value: 7, to: monday)!
    }
    check(times > 900, true, "enough weeks"); check(seen.count, Weekly.sets.count, "every set has its turn")
    check(Weekly.year.count, 12, "twelve months"); check(Weekly.year.flatMap { [$0.first, $0.second] }.allSatisfy { n in Weekly.sets.contains { $0.name == n } }, true, "all of them known")
    for zone in ["Pacific/Kiritimati", "Asia/Tokyo", "Asia/Kolkata", "Europe/London", "America/New_York", "America/Los_Angeles", "Pacific/Pago_Pago"].map({ TimeZone(identifier: $0)! }) {
        var z = Calendar(identifier: .gregorian); z.timeZone = zone
        for (y, m, d) in [(2026, 12, 21), (2027, 3, 15), (2027, 11, 8), (2028, 2, 28)] {
            let four = z.date(from: DateComponents(year: y, month: m, day: d, hour: 4))!
            check(Weekly.now(four, in: zone).name, Weekly.now(four.addingTimeInterval(6 * 86400), in: zone).name, "one week in \(zone.identifier)")
            check(Weekly.now(four, in: zone).name != Weekly.now(four.addingTimeInterval(-1), in: zone).name, true, "a new one at four in \(zone.identifier)")
            check(Weekly.week(four, in: zone), Weekly.week(four.addingTimeInterval(-1), in: zone) + 1, "with the week number")
        }
    }
    let weekly = Weekly.sets.flatMap(\.themes)
    check(Set(Theme.originals + weekly).count, Theme.allCases.count, "every theme has its place"); check(Theme.originals.count + weekly.count, Theme.allCases.count, "and only one"); check(Theme.originals.first, .original, "Classic first"); check(Weekly.sets.allSatisfy { $0.themes.count == 2 }, true, "two by two")
    let id = "local.simpletimer.tests.weekly", d = UserDefaults(suiteName: id)!; d.removePersistentDomain(forName: id); defer { d.removePersistentDomain(forName: id) }
    let w = Weekly(defaults: d), now = Date(), here = Weekly.now(now).themes, gone = weekly.first { !here.contains($0) }!
    w.finished(with: .original, at: now); w.finished(with: gone, at: now); check(w.kept, [], "only this week's can be earned")
    w.finished(with: here[0], at: now); w.finished(with: here[0], at: now); check(w.kept, [here[0]], "one session keeps it")
    let later = (1...20).lazy.map { now.addingTimeInterval(Double($0) * 7 * 86400) }.first { Weekly.now($0).themes != here }!
    check(w.mine(now, on: .original), [], "it is on this week's shelf"); check(w.mine(later, on: here[1]), here, "next week: yours, and the one that is on")
    // What someone kept before stays, whatever it was called.
    d.set(["blossom", "aurora", "moon", "citrus", "from a newer version"], forKey: "themes.kept")
    check(Set(w.kept), [.blossom, .aurora, .moon, .citrus], "all from before"); check(Set(w.mine(later, on: .original) + Weekly.now(later).themes).isSuperset(of: w.kept), true, "and all to pick")
    let next = Weekly.now(later).themes.first { !w.kept.contains($0) } ?? Weekly.now(later).themes[0], before = d.stringArray(forKey: "themes.kept")!
    w.finished(with: next, at: later); check(Array(d.stringArray(forKey: "themes.kept")!.prefix(before.count)), before, "nothing is ever taken off the list")
}

/// Every theme can be read, on the timer and in the windows, and none looks like another.
func colors() {
    func clear(_ a: Int, _ b: Int, _ least: Double, _ what: String) { let c = Look.contrast(a, b); check(c >= least, true, String(format: "%@ can be read, %.2f", what, c)) }
    check(Look.contrast(0, 0xFFFFFF), 21, "black on white")
    for t in Theme.allCases where t != .original {
        let p = t.paint, l = Look.of(t)
        for (under, what) in [(p.left, "the time left"), (p.edge ?? p.left, "its far end"), (p.tray, "the tray")] { clear(p.ink, under, 3, "\(t) on \(what)") }
        clear(p.last, p.end, 3, "\(t) when time is up")
        check(t.isLight, Look.contrast(p.ink, 0xFFFFFF) > 3, "\(t) knows if it is light")
        for page in Set([l.page.light, l.page.dark]) {
            clear(Look.readable(l.accent, on: page), page, 4.5, "\(t), words in the accent on \(String(page, radix: 16))")
            clear(l.accent, page, Weekly.sets[1...3].flatMap(\.themes).contains(t) ? 3 : 2.5, "\(t), the accent on \(String(page, radix: 16))")
        }
        clear(l.accent, l.page.light, [.citrus, .melon, .blossom, .clay, .matcha].contains(t) ? 3.5 : 4.5, "\(t), the accent on its page")
        clear(l.word, l.accent, 3.5, "\(t), words on the accent")
    }
    let seen = Theme.allCases.map { "\($0.paint.left) \($0.paint.tray) \($0.paint.edge ?? 0)" }; check(Set(seen).count, seen.count, "no two the same")
}

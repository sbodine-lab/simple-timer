import AppKit
import Carbon.HIToolbox

// ./test.sh           checks the timer logic
// ./test.sh ui         runs the app for a few seconds and presses everything
// ./test.sh gallery D  saves a picture of every state and theme into folder D

setvbuf(stdout, nil, _IONBF, 0)
var failures = 0
func check<T: Equatable>(_ got: T, _ want: T, _ what: String) {
    if got != want { failures += 1; print("FAIL \(what): got \(got), want \(want)") }
}
func wait(_ s: Double) { RunLoop.main.run(until: Date(timeIntervalSinceNow: s)) }

let suite = "local.simpletimer.tests.\(getpid())"
UserDefaults().removePersistentDomain(forName: suite)
let store = UserDefaults(suiteName: suite)!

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
    for (text, icon, rest) in [("45 min school", "school", 2700), ("25 for IB prep", "bank", 1500), ("ib recruiting 1h 30", "bank", 5400), ("30 min case club", "tower", 1800), ("1:30 #school", "school", 90), ("half an hour of homework", "school", 1800), ("study an hour and a half", "school", 5400), ("54min and 2sec for ib", "bank", 3242)] as [(String, String, Double)] {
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
    for t in ["25", "45 min school", "45 min school homework", "10 min coffee break", "banana", "54min and 2sec", "twenty five minutes", "until noon", "an hour and a half", "+5", "ib", "25 for IB prep", "5 more minutes", "min 5 sec", "min 5 sex"] {
        check(splitAim(t, g)?.aim ?? "none", "none", "no goal in \(t)")
    }
    aims(); deadlines()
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
    // Which places are which.
    check(Focus.host("https://m.youtube.com/watch?v=1"), "youtube.com", "a video"); check(Focus.host("https://www.docs.google.com/a"), "docs.google.com", "a document"); check(Focus.host("chrome://newtab/"), nil, "a blank tab")
    check(Focus.host("https://notyoutube.com"), "notyoutube.com", "only the real one"); check(Focus.host("https://netflix.com.evil.io/x"), "netflix.com.evil.io", "not a lookalike"); check(Focus.host("https://studio.youtube.com"), "studio.youtube.com", "your own channel")
    check(Focus.site("youtube.com").name, "YouTube", "its name"); check(Focus.site("instagram.com").name, "Instagram", "another"); check(Focus.site("canvas.school.edu").name, "canvas.school.edu", "any other"); check(Focus.often("site:canvas.school.edu"), false, "school is work")
    for (k, want) in [(Focus.Kind.chrome, ["acTa", "URL "]), (.safari, ["cTab", "pURL"])] { let q = Focus.question(k).description; check(want.allSatisfy(q.contains), true, "asks \(k) the right thing: \(q)") }

    // Presents, the town, and a day off.
    let gd = UserDefaults(suiteName: "local.simpletimer.tests.game5")!; gd.removePersistentDomain(forName: "local.simpletimer.tests.game5")
    let g5 = Game(defaults: gd), midday = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: Date())!
    func on(_ ago: Int, _ n: Int) { g5.now = { midday.addingTimeInterval(Double(-ago) * 86400) }; g5.size = .light; for _ in 0..<n { _ = g5.finish(worked: 1500) } }
    check(g5.nextGift?.id, "flower", "first present"); on(12, 2); check(g5.has(Gift.all[0]), true, "after one session"); check(g5.wearing, ["flower"], "and Pip puts it on"); check(g5.town.count, 3, "two homes and a landmark")
    on(11, 1); check(g5.wearing, ["flower", "bow"], "different spots together"); g5.remove(g5.sessions.last!); check(g5.has(Gift.all[1]), true, "a present is for keeps")
    g5.wear(Gift.all[3], true); check(g5.wearing.contains("party"), false, "not before it is earned")
    gd.removePersistentDomain(forName: "local.simpletimer.tests.game5"); let g6 = Game(defaults: gd)
    func day(_ ago: Int) { g6.now = { midday.addingTimeInterval(Double(-ago) * 86400) }; g6.size = .light; for _ in 0..<2 { _ = g6.finish(worked: 1500) } }
    for a in [9, 8, 7, 5, 4, 3, 2, 1] { day(a) }; g6.now = { midday }; check(g6.streak, 8, "one day off is free")
    gd.removePersistentDomain(forName: "local.simpletimer.tests.game5"); let g7 = Game(defaults: gd)
    for a in [6, 5, 3, 1] { g7.now = { midday.addingTimeInterval(Double(-a) * 86400) }; g7.size = .light; for _ in 0..<2 { _ = g7.finish(worked: 1500) } }; g7.now = { midday }; check(g7.streak, 2, "but not two in a week")
    g7.plantFlag(); check(Game(defaults: gd).sessions.last?.flag, true, "flags are remembered"); gd.removePersistentDomain(forName: "local.simpletimer.tests.game5")

    // Sounds: clicks are short and quieter than any alarm, nothing clips, everything ends in silence.
    func peak(_ s: [Double]) -> Double { s.map(abs).max()! }
    /// How long a sound lasts before it is down to 5% of its loudest point, in ms.
    func length(_ s: [Double]) -> Double { Double(s.lastIndex { abs($0) > peak(s) * 0.05 }!) / SoundBoard.rate * 1000 }
    func energy(_ s: [Double]) -> Double { s.reduce(0) { $0 + $1 * $1 } }
    let quietest = Alarm.allCases.map { energy(SoundBoard.samples($0)) }.min()!
    for sfx in Sfx.allCases {
        for take in 0..<3 {
            let s = SoundBoard.samples(sfx, take: take)
            check(energy(s) < quietest / (Sfx.moments.contains(sfx) ? 3 : 20), true, "\(sfx) is quieter than the alarms"); check(peak(s) > 0.02, true, "\(sfx) can be heard")
            check(length(s) < (Sfx.moments.contains(sfx) ? 1000 : sfx == .pip ? 410 : [.reject, .land].contains(sfx) ? 130 : [.start, .pause].contains(sfx) ? 85 : 60), true, "\(sfx) is only a tap"); check(s.last!, 0, "\(sfx) ends in silence")
        }
    }
    for sfx in Sfx.allCases { // no two takes alike
        let all = (0..<SoundBoard.takes(sfx)).map { SoundBoard.samples(sfx, take: $0) }
        check(Set(all.map { $0.map { Int($0 * 32_767) } }).count, all.count, "\(sfx) never sounds quite the same")
        let loud = all.map(peak); check(loud.max()! / loud.min()! < 1.35, true, "\(sfx) stays about as loud")
    }
    for a in Alarm.allCases {
        let s = SoundBoard.samples(a)
        check(peak(s) < 0.95 && peak(s) > 0.15, true, "\(a) is loud enough and clean"); check(s.last!, 0, "\(a) ends in silence")
    }
    let soundDefaults = UserDefaults(suiteName: "local.simpletimer.tests.sounds")!
    soundDefaults.removePersistentDomain(forName: "local.simpletimer.tests.sounds")
    check(SoundBoard(defaults: soundDefaults).alarm, .chime, "the chime is the first alarm")
    let board = SoundBoard(defaults: soundDefaults); board.alarm = .bowl
    check(SoundBoard(defaults: soundDefaults).alarm, .bowl, "remembers the alarm")
    board.alarm = nil; check(SoundBoard(defaults: soundDefaults).alarm, nil, "remembers no alarm"); check(board.clicksOn, true, "no alarm still clicks")
    board.alarm = .bell; board.clicksOn = false
    check(SoundBoard(defaults: soundDefaults).alarm, .bell, "clicks off keeps the alarm"); check(SoundBoard(defaults: soundDefaults).clicksOn, false, "remembers clicks off")
    soundDefaults.removePersistentDomain(forName: "local.simpletimer.tests.sounds")
    print(failures == 0 ? "All logic checks passed" : "\(failures) failed")
}

/// Runs the whole app in this process and presses its real buttons and keys.
/// Changing tabs: nothing jumps, fast clicking is fine, and it ends exactly where it should.
func motion(_ d: AppDelegate) {
    var s = Spring(0, to: 100), most: CGFloat = 0
    for _ in 0..<60 { s.step(1 / 60); most = max(most, s.x) }
    check(most <= 100, true, "never overshoots"); check(s.rests(), true, "settles within a second")
    var a = Spring(0, to: 100), b = a; a.step(0.1); for _ in 0..<10 { b.step(0.01) }
    check(abs(a.x - b.x) < 0.001, true, "a late frame lands in the same place")

    let t = d.today, g = d.game
    for _ in 0..<14 { _ = g.finish(worked: 1500) }; g.newGift = nil
    func ms(_ body: () -> Void) -> Double { let n = DispatchTime.now().uptimeNanoseconds; body(); return Double(DispatchTime.now().uptimeNanoseconds - n) / 1e6 }
    func ready(_ tab: Today.Tab) -> Double { ms { t.open(tab); t.window!.displayIfNeeded(); CATransaction.flush() } }
    t.show(takeFocus: false); wait(0.4)
    let stage = t.stage!, w = t.window!
    print("  tab ready to move, first time:", [Today.Tab.town, .pip, .today].map { String(format: "%.0f ms", ready($0)) }.joined(separator: ", "))
    wait(0.8)
    print("  and after that:", [Today.Tab.town, .pip, .today].map { let r = ready($0); wait(0.7); return String(format: "%.0f ms", r) }.joined(separator: ", "))
    check(stage.resting, true, "at rest")

    // Every refresh of a real change, one after the other.
    let frame = w.frame
    t.open(.town)
    var places: [CGFloat] = [stage.sheet!.shift.x], gaps: [Double] = [], lastTick = CACurrentMediaTime(), work = 0.0
    check(places[0], Stage.distance, "comes in from the right")
    let until = Date(timeIntervalSinceNow: 0.8)
    while Date() < until, !stage.resting {
        RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.02))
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
    t.open(.town); w.close(); wait(0.1); check(stage.resting, true, "closing halfway leaves nothing behind"); check(w.alphaValue, 1, "and the window is whole")
    t.show(takeFocus: false); wait(0.1); d.openSettings(over: t.window!); wait(0.5)
    check(d.setup.window!.isVisible, true, "settings take over"); check(d.setup.window!.alphaValue, 1, "in full"); check(t.window!.isVisible, false, "and the day is closed"); check(t.window!.alphaValue, 1, "ready for next time")
    d.setup.window!.close()
    while let last = g.sessions.last { g.remove(last) }
}

/// What the goals remember, without any windows.
func aims() {
    let d = UserDefaults(suiteName: "local.simpletimer.tests.aims")!
    d.removePersistentDomain(forName: "local.simpletimer.tests.aims")
    let a = Aims(defaults: d)
    check(a.due(worked: 900, total: 1500), false, "a plain timer is never asked about")
    a.begin("outline the essay", guess: 1500)
    check(a.now?.text ?? "", "Outline the essay", "goal text")
    check(a.due(worked: 700, total: 1500), false, "too early to ask"); check(a.due(worked: 750, total: 1500), true, "halfway")
    a.asked(); check(a.due(worked: 900, total: 1500), false, "asked once")
    a.stuck(); check(Aims(defaults: d).now == a.now, true, "a goal survives a quit")
    a.again(worked: 1500); check(a.close(done: true, worked: 600)?.spent, 2100, "rounds add up"); check(a.now == nil, true, "goal over")
    a.begin("tiny", guess: 1500); check(a.close(done: false, worked: 60) == nil, true, "a minute was not a try")
    check(a.pace == nil, true, "too early for a pace")
    for _ in 0..<2 { a.begin("more", guess: 1500); a.close(done: true, worked: 2100) }
    check(a.pace, 1.4, "pace"); check(a.likely(1500), 2100, "a truer guess"); check(a.paceWords, "usually 1.4× your guess", "pace in words")
    a.begin("dropped", guess: 1500); a.close(done: false, worked: 900)
    let b = Aims(defaults: d); check(b.records.count, 4, "records kept"); check(b.finished, 3, "finished")
    d.removePersistentDomain(forName: "local.simpletimer.tests.aims")
}

/// Pip comes along, holds back when pulled far, and always ends up exactly at home.
func touch() {
    let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 300), styleMask: .borderless, backing: .buffered, defer: false)
    let host = NSView(frame: NSRect(x: 0, y: 0, width: 300, height: 300)), p = PipView(.happy, [], side: 104) {}
    w.contentView = host; host.addSubview(p)
    p.pickUp(); check(p.held, true, "picked up"); check(p.mood, .wow, "and surprised")
    p.drag(to: CGPoint(x: 60, y: 20)); for _ in 0..<60 { p.step(1 / 60) }
    let near = p.layer!.transform.m41; check(near > 40 && near < 60, true, "close by it follows the hand")
    p.drag(to: CGPoint(x: 2000, y: 0)); for _ in 0..<60 { p.step(1 / 60) }
    check(p.layer!.transform.m41 < 230, true, "but never leaves")
    p.letGo(); check(p.held, false, "let go"); var n = 0
    while !p.resting, n < 400 { p.step(1 / 60); n += 1 }
    check(n < 200, true, "home within three seconds"); check(CATransform3DIsIdentity(p.layer!.transform), true, "exactly at home"); check(p.mood, .happy, "and itself again")
    p.look(at: NSPoint(x: 300, y: 300)); p.look(at: nil)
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
    check(Holiday.birthday.greeting(at(3, 9, 2027), cal, years: 1), "Your town turns one", "and is one"); check(Holiday.christmas.greeting(at(12, 10), cal), nil, "an ordinary day in December")
    for h in Holiday.allCases { for n in h.pieces where !["bigtree", "litpine", "snowman", "sleigh"].contains(n) { check(TownArt.image(n, { var w = Weather(at(7, 7)); w.light = .night; return w }()) != nil, true, "a picture of \(n)") } }
    for g in Gift.extras { check(Bundle.main.path(forResource: "icons/wear-\(g.id)", ofType: "png") != nil || Pip.picture(.happy, [g.id]).size.width > 0, true, "a picture of the \(g.title)") }
    let g = d.game, was = g.now
    defer { g.now = was; g.store.removeObject(forKey: "pip.kept"); g.holidays = .calendar; d.decorate() }
    g.holidays = .calendar; g.now = { at(1, 5) }; d.sounds.alarm = .chime; d.decorate(); g.now = { at(12, 20) }; d.decorate()
    let hat = Gift.all.first { $0.id == "straw" }!, had = g.wearing.filter { $0 != "santa" }
    check(g.wearing.contains("santa"), true, "a Santa hat by itself"); check(d.sounds.ringing, .jingle, "and the jingle"); check(d.sounds.alarm, .chime, "without losing the chime"); check(g.nextGift?.id != "santa", true, "not a present to wait for")
    d.sounds.pick(.bowl); check(d.sounds.ringing, .bowl, "another alarm wins"); d.sounds.pick(.jingle); check(d.sounds.ringing, .jingle, "and back"); check(d.sounds.alarm, .bowl, "the usual one is remembered")
    d.sounds.pick(nil); check(d.sounds.ringing, nil, "silence stays silent"); d.sounds.pick(.chime)
    if g.has(hat) { g.wear(hat, true); check(g.wearing.contains("santa"), false, "another hat replaces it"); check(g.wearing.contains("straw"), true, "and is on") }
    g.wear(.santa, true); check(g.wearing.contains("santa"), true, "Santa again"); check(g.wearing.contains("straw"), false, "one hat at a time")
    g.now = { at(1, 2) }; d.decorate(); check(g.wearing.contains("santa"), false, "gone after New Year"); check(d.sounds.ringing, .chime, "the usual alarm is back"); check(Set(had).isSubset(of: g.wearing), true, "and what was on before")
    // Working through a holiday keeps its outfit.
    g.now = { at(10, 30) }; d.decorate(); check(g.wearing.contains("witch"), true, "a witch hat"); check(d.sounds.ringing, .chime, "and no jingle")
    let gift = g.newGift; g.newGift = nil; g.store.removeObject(forKey: "pip.kept"); let s = g.finish(worked: 1500)!; check(g.newGift, .witch, "earned for good"); g.newGift = nil
    g.now = { at(11, 5) }; d.decorate(); check(g.wearing.contains("witch"), false, "put away"); check(g.gifts.contains(.witch), true, "but in the wardrobe"); check(g.gifts.contains(.santa), false, "unlike one never earned")
    g.wear(.witch, true); check(g.wearing.contains("witch"), true, "any day of the year"); g.wear(.witch, false); g.remove(s); g.newGift = gift
    g.tone = .mint; check(g.wearing.last, "tone-mint", "a color"); g.wear(.santa, true); check(g.wearing.filter { $0.hasPrefix("tone") }.count, 1, "one color"); g.tone = .coral; check(g.wearing.contains { $0.hasPrefix("tone") }, false, "coral is just Pip")
    g.holidays = .christmas; check(g.holiday, .christmas, "all year if you like"); g.holidays = .off; g.now = { at(12, 25) }; check(g.holiday, nil, "or not at all")
    for n in ["bigtree", "litpine", "snowman", "sleigh", "plot"] { check(TownArt.image(n, .snowyDay) != nil, true, "a picture of \(n)") }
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
    for w in [at(12, 23), at(7, 12)] { for n in TownScene.names(all, w).union(["flag", "boat", "isle", "whale", "blimp", "rocket", "ship", "car0", "taxi3"]) { check(TownArt.image(n, w) != nil, true, "a picture of \(n)") } }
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
    check(Deadlines(defaults: d).coming.count, 2, "kept"); a.remove(a.coming[0]); check(a.coming.count, 1, "removed")
    check(Deadlines.sounds("STATS 250 Midterm"), true, "an exam"); check(Deadlines.sounds("Lunch with Alex"), false, "not lunch"); check(Deadlines.sounds("Problem set 4 due"), true, "due")
    d.removePersistentDomain(forName: suite)
}

/// A whole session with something to finish, on the real timer window.
func goals(_ d: AppDelegate) {
    d.sounds.alarm = nil
    d.focus.looks = false
    if d.model.hasTimer { d.resetTimer() }
    let before = d.game.sessions.count
    func skip(_ s: Double) { d.model.add(-s) }
    check(d.begin("25 outline the essay"), true, "a goal starts a timer"); check(d.model.total, 1500, "for 25 minutes"); check(d.view.aim, "Outline the essay", "it is shown")
    d.aims.asked(); d.reached()
    check(d.model.hasTimer, false, "done early ends it"); check(d.game.sessions.count, before, "seconds of work build nothing"); check(d.aims.records.last?.done, true, "but it is remembered"); check(d.view.praise != nil, true, "a kind word")
    d.begin("25 outline the essay"); d.checkIn(); check(d.view.ask, .halfway, "Pip asks")
    d.answer(false); check(d.model.remaining <= 300, true, "stuck leaves five minutes"); check(d.view.ask == nil, true, "question gone"); check(d.view.aim, "5 more, then move on", "and says so")
    skip(299); wait(1.2)
    check(d.model.finished, true, "time is up"); check(d.view.ending, .done, "did you finish?")
    d.stopAlarm(); check(d.model.finished, true, "the first tap only quiets it")
    d.ended(false); check(d.view.ending, .moveOn(5), "time to move on?")
    d.ended(false); check(d.model.remaining > 298, true, "five more"); check(d.aims.now?.round, 2, "second round")
    skip(299); wait(1.2); d.ended(false); d.ended(true)
    check(d.model.hasTimer, false, "moved on"); check(d.aims.now == nil, true, "goal let go")
    // Work that ends early counts, breaks never do, and scrolling cannot end anything.
    func pretend(_ s: Double) { d.model.pretendWorked(s) }
    var n = d.game.sessions.count
    d.game.onBreak = false; d.game.label = d.game.labels[1]
    d.begin("45"); pretend(2400); d.resetTimer(); check(d.game.sessions.count, n + 1, "40 of 45 minutes counts"); check(d.game.sessions.last?.seconds, 2400, "for the time worked"); n += 1
    d.begin("45"); pretend(700); d.begin("25 ib"); check(d.game.sessions.count, n + 1, "so does moving to a new timer"); check(d.game.sessions.last?.label, d.game.labels[1].name, "under the old label"); n += 1
    d.begin("10 min break"); check(d.game.sessions.count, n, "too short to count"); check(d.model.lastDuration, 1500, "a break is not the usual time")
    pretend(900); d.begin("25"); check(d.game.sessions.count, n, "a break builds nothing"); check(d.game.onBreak, false, "back to work")
    d.begin("25"); pretend(1499); skip(1499); wait(1.2); n += 1; check(d.view.rests, true, "work ends with a break"); d.ended(false); check(d.game.onBreak, true, "the button starts it"); check(d.model.total, 300, "five minutes"); skip(299); wait(1.2); check(d.view.rests, false, "a break ends with work"); d.stopAlarm()
    d.begin("break"); check(d.model.total, 300, "a break is five minutes"); skip(299); wait(1.2); d.startAgain(); check(d.model.total, 1500, "again after a break is work")
    pretend(900); d.begin("+5"); check(d.game.sessions.count, n, "adding time ends nothing")
    for _ in 0..<60 { d.addTime(-60, scrolling: true) }; check(d.model.remaining <= 60 && d.model.remaining > 55, true, "scrolling stops at a minute"); d.resetTimer(); n = d.game.sessions.count
    d.begin("25 call the bank"); pretend(240); d.reached(); check(d.game.sessions.count, n + 1, "a goal reached early counts"); check(d.game.sessions.last?.flag, true, "with a flag")
    d.today.window?.close(); d.game.newGift = nil
    // Every question fits, even on a tiny timer.
    for size in [NSSize(width: 150, height: 56), NSSize(width: 100, height: 36)] {
        d.panel.setFrame(NSRect(origin: d.panel.frame.origin, size: size), display: true); d.begin("25 outline the essay"); d.checkIn()
        let shown = d.view.subviews.compactMap { $0 as? CapsuleButton }.filter { !$0.isHidden }
        check(shown.count, 2, "both answers on \(Int(size.width))"); check(shown.allSatisfy { d.view.bounds.contains($0.frame) }, true, "inside it")
        d.answer(true); check(d.panel.frame.size, size, "back to its size"); d.resetTimer()
    }
    d.panel.setFrame(NSRect(origin: d.panel.frame.origin, size: NSSize(width: 230, height: 96)), display: true)
    d.begin("25 a second goal"); d.begin("10"); check(d.aims.now == nil, true, "a plain timer has no goal"); check(d.view.aim == nil, true, "and shows none")
    skip(599); wait(1.2); check(d.view.ending == nil, true, "a plain ending"); d.stopAlarm(); check(d.model.hasTimer, false, "one tap ends a plain timer")
}

func ui() {
    let app = NSApplication.shared
    let d = AppDelegate()

    app.setActivationPolicy(.accessory)
    d.sounds.volume = 0
    d.focus.looks = false; d.metPip = true
    d.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
    wait(0.3)
    let panel = d.panel!, view = d.view!, model = d.model
    check(panel.isVisible, true, "window shows at launch"); check(model.phase, .timer, "--start works")
    check(panel.isKeyWindow, false, "does not take the keyboard")
    model.reset(); panel.orderOut(nil); panel.orderFrontRegardless(); d.setup.show(takeFocus: false); wait(0.3)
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
    let plus = buttons(view).first { $0.toolTip == "5 minutes more" }!, box = plus.convert(plus.bounds, to: view)
    check(view.hitTest(NSPoint(x: box.midX, y: box.maxY + 4)) === plus, true, "a near miss still hits the button")
    press("5 minutes more"); check(model.displayText, "15 min", "+5")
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
    check(model.phase, .input, "⌃⌥T opens typing"); check(panel.isKeyWindow, true, "has the keyboard (always fails while the Mac is locked)")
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
    d.sounds.clicksOn = false; d.setAlarm(.bell); d.sounds.play(.tap); check(d.sounds.count, clicksBefore + 3, "clicks off still rings")
    d.setAlarm(wasAlarm); d.sounds.stopAlarm(); d.sounds.clicksOn = true
    _ = since(); d.today.show(takeFocus: false); d.today.window!.displayIfNeeded(); CATransaction.flush()
    let first = since(); d.today.show(takeFocus: false); d.today.window!.displayIfNeeded(); CATransaction.flush()
    print("  open Today:", first, "the first time, then", since())
    for n in ["home", "bank", "school", "tower", "hall", "lighthouse", "shop", "cabin", "cup", "balloon", "wheel", "castle", "plot", "clock", "light", "medium", "heavy"] { check(Icon.image(n).size.width > 1, true, "icon \(n)") }
    d.today.show(takeFocus: false, built: true); wait(0.1); check(app.keyWindow == nil, true, "today does not take the keyboard")
    d.today.choose(d.game.labels[0]); check(d.game.today.count, 1, "one session so far"); d.today.window!.close()

    model.reset(); d.setTheme(.paper); d.setup.show(takeFocus: false)
    wait(0.3)
    if let w = app.windows.first(where: { $0.title == "Simple Timer" && $0 !== panel && $0.isVisible }) {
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
    print("  welcome pages:", Welcome.Page.allCases.map { p in ms { d.welcome.go(to: p) } }.joined(separator: ", "), " open settings:", ms { d.setup.show(takeFocus: false); d.setup.window!.displayIfNeeded() }); d.setup.window!.close(); d.welcome.go(to: .hello)
    func inWelcome<T: NSView>(_: T.Type) -> [T] { func all(_ v: NSView) -> [T] { ((v as? T).map { [$0] } ?? []) + v.subviews.flatMap(all) }; return d.welcome.window!.contentView.map(all)! }
    // As someone new, with nothing in town yet.
    let savedGame = ["game.sessions", "game.labels", "game.label", "town.starter"].map { ($0, d.defaults.object(forKey: $0)) }, wasLabels = d.game.labels
    d.defaults.removeObject(forKey: "game.sessions"); d.defaults.removeObject(forKey: "town.starter"); d.game.load(); d.welcomed = false; d.metPip = false; d.welcome.go(to: .hello)
    bubble("Hi, Pip"); check(d.welcome.page, .pip, "Pip's page"); inWelcome(ToneDot.self)[2].performClick(nil); check(d.game.tone, .mint, "a color for Pip"); check(inWelcome(PipView.self)[0].wearing.contains("tone-mint"), true, "seen at once"); inWelcome(ToneDot.self)[0].performClick(nil)
    bubble("That's you"); check(d.welcome.page, .build, "building page")
    let hadTimer = model.hasTimer, lastTime = model.lastDuration
    let demo = inWelcome(TimerView.self)[0]
    inWelcome(Pill.self)[3].performClick(nil); check(demo.field.stringValue, "25 outline the essay", "an example fills in")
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
    bubble("10"); check(model.displayText, "10 min", "welcome starts a timer"); check(d.welcome.window == nil, true, "and closes"); check(d.welcomed, true, "and is done"); check(d.game.labels.map(\.name), ["Writing", "School"], "with the work that was picked")
    wait(0.8); check(panel.frame, place, "the timer lands in its place")

    // Someone who saw an earlier welcome keeps their own kinds of work.
    d.metPip = false; d.openHome(takeFocus: false); check(d.welcome.page, .hello, "meets Pip"); bubble("Hi, Pip"); bubble("That's you"); d.welcome.next(); check(d.welcome.page, .day, "skipping what they know"); bubble("Maybe later"); check(d.metPip, true, "once"); check(model.displayText, "10 min", "their timer carries on"); check(d.game.labels.count, 2, "and labels stay"); d.today.window?.close(); wait(0.7)
    for (k, v) in savedGame { if let v { d.defaults.set(v, forKey: k) } else { d.defaults.removeObject(forKey: k) } }
    d.game.setLabels(wasLabels); d.game.load()

    // Staying on task.
    let tube = Focus.site("youtube.com"), docs = Focus.site("docs.google.com")
    d.setFocus(true); d.startTimer(1500); var t = 100.0
    func be(_ p: Focus.Place, for s: Double) { d.focus.arrive(p, at: t); t += s; d.focus.arrive(p, at: t) }
    be(docs, for: 60); check(view.question, nil, "work is never questioned"); be(tube, for: 2); check(view.question, nil, "a glance is fine")
    be(tube, for: 4); check(view.question, "YouTube", "then Pip asks"); check(model.running, true, "while time goes on"); check(buttons(view).map(\.toolTip!), ["It's for this session", "Take me back to work"], "yes or no")
    be(docs, for: 1); check(view.question, nil, "leaving answers it"); be(tube, for: 5); press("It's for"); check(view.question, nil, "yes"); be(docs, for: 1); be(tube, for: 60); check(model.running, true, "yes lasts for the session"); check(d.focus.wandered, false, "and is not wandering")
    d.startTimer(1500); be(tube, for: 5); press("Take me back"); check(model.held, true, "no makes the time wait"); check(model.running, false, "really"); check(d.focus.wandered, true, "and counts as wandering")
    check(d.carrier.panel?.isVisible, true, "Pip comes to get you"); check(app.keyWindow == nil, true, "without taking the keyboard"); wait(1)
    let carried = d.carrier.panel!.frame, screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) }!.visibleFrame; check(abs(carried.midX - screen.midX) < 2, true, "to the middle of the screen")
    d.carrier.leave(); wait(1); check(d.carrier.panel == nil, true, "and goes home")
    be(docs, for: 0.1); check(model.running, true, "coming back carries on"); be(tube, for: 3); check(model.running, true, "a moment to turn round"); be(tube, for: 3); check(model.held, true, "then it waits without asking")
    click(NSPoint(x: 115, y: 70)); check(model.running, true, "a click says it was work after all"); be(tube, for: 60); check(model.running, true, "for this session")
    d.startTimer(1500); be(tube, for: 11); check(model.held, true, "remembered next time"); d.setFocus(false); check(model.running, true, "switching it off lets go"); d.focus.unmark(tube.id); d.setFocus(true)
    d.togglePause(); check(model.held, false, "your own pause is just a pause"); d.togglePause(); d.resetTimer(); check(view.question, nil, "nothing left over"); d.setFocus(false); d.startTimer(600)

    // The home window's three sides.
    d.openToday(); d.today.open(.town); check(d.today.tab, .town, "town"); d.today.open(.pip); check(d.today.tab, .pip, "pip"); d.today.window!.close(); d.openToday(); check(d.today.tab, .today, "opens on today"); d.today.window!.close()

    // Every way of clicking the icon ends with a window in front.
    func clickIcon(_ what: String) {
        _ = d.applicationShouldHandleReopen(app, hasVisibleWindows: true); wait(0.05)
        check(d.today.window!.isVisible && d.today.window!.isKeyWindow, true, "icon, \(what)")
    }
    clickIcon("timer running"); clickIcon("already open"); d.today.window!.close()
    d.hideTimer(); clickIcon("timer hidden"); check(panel.isVisible, true, "and the timer is back"); d.today.window!.close()
    panel.setFrameOrigin(NSPoint(x: 9000, y: 9000)); clickIcon("timer off the screen"); check(NSScreen.screens.contains { $0.frame.contains(NSPoint(x: panel.frame.midX, y: panel.frame.midY)) }, true, "and the timer is back on it"); d.today.window!.close()
    d.togglePause(); clickIcon("timer paused"); d.today.window!.close()
    d.startTimer(1); wait(1.2); clickIcon("alarm ringing"); check(model.phase, .input, "and the alarm stops")
    // Typing in Today.
    func entry() -> TimeEntry { func find(_ v: NSView) -> TimeEntry? { v as? TimeEntry ?? v.subviews.lazy.compactMap(find).first }; return find(d.today.window!.contentView!)! }
    check(entry().field.currentEditor() != nil, true, "ready to type at once")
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
    goals(d)
    let build = try! String(contentsOfFile: "build.sh", encoding: .utf8), newest = News.text.split(separator: "\n")[0].dropFirst(2)
    check(build.contains("<string>\(newest)</string>"), true, "the change log is up to date")
    // Come back in the morning to a session that ran out in the night.
    let had = d.game.sessions.count, t0 = Date().timeIntervalSince1970
    for (k, v) in ["saved.total": 2700.0, "saved.end": t0 - 1000, "saved.worked": 2400, "saved.at": t0 - 1300] { d.defaults.set(v, forKey: k) }
    d.defaults.set(true, forKey: "saved.there"); d.defaults.removeObject(forKey: "saved.paused")
    _ = d.model.restore(); check(d.game.sessions.count, had + 1, "the work counts"); check(d.game.sessions.last?.seconds, 2400, "all forty minutes"); check(d.model.hasTimer, false, "nothing left ringing")
    check(d.today.note?.contains("40 min counted"), true, "and it says so"); d.today.show(takeFocus: false)
    let kept = d.game.sessions.last!; d.game.remove(kept); d.game.putBack(kept); check(d.game.sessions.contains(kept), true, "undo")
    check(d.today.story(of: d.game.week.last!.date).contains { $0.more.hasPrefix("40 min") }, true, "the day tells about it"); d.game.remove(kept); d.today.window!.close()
    touch(); town(); holiday(d)
    d.news.show(takeFocus: false); check(d.news.window!.isVisible, true, "what's new opens"); check(app.keyWindow == nil, true, "quietly"); d.news.window!.close()
    motion(d)
    print(failures == 0 ? "All app checks passed" : "\(failures) failed")
    UserDefaults().removePersistentDomain(forName: ProcessInfo.processInfo.processName)
}

/// Pictures of the settings window, behind everything else.
/// Draws a window without the screen, so it also works while the Mac is locked. Glass comes out clear.
func snap(_ w: NSWindow, _ path: String) {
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

func setupPictures(_ folder: String) {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let d = AppDelegate()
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
    d.setup.show(takeFocus: false)
    let w = d.setup.window!
    for (name, look) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
        w.appearance = NSAppearance(named: look); shoot(w, "setup-\(name)")
    }
    w.close()
    d.welcome.show(takeFocus: false)
    for (i, p) in Welcome.Page.allCases.enumerated() { d.welcome.go(to: p); shoot(d.welcome.window!, "welcome-\(i + 1)") }
    d.welcome.showHome(); shoot(d.welcome.window!, "welcome-3b")
    d.welcome.window!.appearance = NSAppearance(named: .darkAqua)
    for p in [Welcome.Page.pip, .work] { d.welcome.go(to: p); shoot(d.welcome.window!, "welcome-dark-\(p)") }
    d.welcome.window!.close()
    let g = d.game
    g.size = .medium
    d.model.reset()
    d.welcomed = true; d.metPip = true; d.focus.looks = false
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
    g.addLabel("Case club")
    for (i, m) in [25, 50, 45].enumerated() { g.label = g.labels[i]; _ = g.finish(worked: Double(m) * 60) }
    g.label = g.labels[0]; g.newGift = nil
    d.today.show(takeFocus: false); shoot(d.today.window!, "today-2going")
    d.today.window!.appearance = NSAppearance(named: .darkAqua); shoot(d.today.window!, "today-3dark")
    d.today.open(.town); shoot(d.today.window!, "town-3dark"); d.today.window!.appearance = nil; d.today.open(.pip); shoot(d.today.window!, "pip-2going"); d.today.open(.town); shoot(d.today.window!, "town-2going"); d.today.open(.today)
    d.deadlines.add(d.deadlines.read("Superday in 3 days", label: "")!); d.today.show(takeFocus: false); shoot(d.today.window!, "date-1")
    for (i, look) in [NSAppearance.Name.aqua, .darkAqua].enumerated() {
        let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first!
        d.carrier.show(.init(title: i == 0 ? "Hey. Back we go." : "I can do this all day.", reason: d.deadlines.nudge(d.deadlines.coming[0])), work: Spot(app: finder, address: nil, place: .init(id: "f", name: "Finder")), from: d.panel.frame, forWork: {}, halfway: {})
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
    d.setTheme(.matcha); v.field.stringValue = "an hour and a half"; v.refresh(); shoot(p, "typed-9")
    v.field.stringValue = ""; v.mouseExited(with: NSEvent()); d.model.start(1); wait(1.1); v.refresh(); shoot(p, "typed-6done")
    UserDefaults().removePersistentDomain(forName: ProcessInfo.processInfo.processName)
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
    for t in Theme.allCases {
        shot("\(t.rawValue)-1run", t, medium, running)
        shot("\(t.rawValue)-2hover", t, medium, hover: true, running)
        shot("\(t.rawValue)-3paused", t, medium) { m, v in running(m, v); m.togglePause() }
        shot("\(t.rawValue)-4input", t, medium) { _, _ in }
        shot("\(t.rawValue)-4point", t, medium, hover: true) { _, _ in }
        shot("\(t.rawValue)-5done", t, medium, finished)
        shot("\(t.rawValue)-6pip", t, medium) { m, v in v.wearing = ["bow"]; running(m, v) }
        shot("\(t.rawValue)-7asks", t, medium) { m, v in v.wearing = []; running(m, v); v.question = "YouTube" }
        shot("\(t.rawValue)-8waits", t, medium) { m, v in v.wearing = []; running(m, v); m.hold() }
        for (i, a) in [Ask.halfway, .place("Instagram"), .moveOn(10)].enumerated() { shot("\(t.rawValue)-s\(i)", t, NSSize(width: 150, height: 56)) { m, v in v.wearing = []; running(m, v); v.ask = a } }
        shot("\(t.rawValue)-g1aim", t, medium) { m, v in v.wearing = []; running(m, v); v.aim = "Outline the history essay for Monday" }
        shot("\(t.rawValue)-g2half", t, medium) { m, v in v.wearing = []; running(m, v); v.ask = .halfway }
        shot("\(t.rawValue)-g3hover", t, medium, hover: true) { m, v in v.wearing = []; running(m, v); v.aim = "Outline" }
        shot("\(t.rawValue)-g4done", t, medium) { m, v in v.wearing = []; v.ending = .done; finished(m, v) }
        shot("\(t.rawValue)-g5move", t, medium) { m, v in v.wearing = []; v.ending = .moveOn(10); finished(m, v) }
        shot("\(t.rawValue)-g6praise", t, medium) { _, v in v.praise = "Finished in 23 min" }
        shot("\(t.rawValue)-9cheer", t, medium) { m, v in v.wearing = ["party"]; finished(m, v) }
    }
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

switch CommandLine.arguments.dropFirst().first {
case "gallery": gallery(CommandLine.arguments[2])
case "ui": ui()
case "sounds": // ./test.sh sounds D  writes every sound into folder D as a file
    let folder = URL(fileURLWithPath: CommandLine.arguments[2])
    for s in Sfx.allCases { for t in 0..<SoundBoard.takes(s) { try! SoundBoard.wav(SoundBoard.samples(s, take: t)).write(to: folder.appendingPathComponent("click-\(s)-\(t).wav")) } }
    for a in Alarm.allCases { try! SoundBoard.wav(SoundBoard.samples(a)).write(to: folder.appendingPathComponent("alarm-\(a).wav")) }
case "setup": setupPictures(CommandLine.arguments[2])
default: logic()
}
UserDefaults().removePersistentDomain(forName: suite)
exit(failures == 0 ? 0 : 1)

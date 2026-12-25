import AppKit

// What is saved, earned and dated: coming from an older version and going back to it, backups, trips, clocks that are wrong,
// and every single day until 2029. Tests/saved has settings written by 8.3 and 9.0 themselves, with nobody's real days in them.

private let ny: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "America/New_York")!; return c }()
private func zone(_ id: String) -> Calendar { var c = ny; c.timeZone = TimeZone(identifier: id)!; return c }
private func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0, _ c: Calendar = ny) -> Date { c.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))! }
private func older(_ v: String) -> [String: Any] { NSDictionary(contentsOfFile: "Tests/saved/from-\(v).plist") as! [String: Any] }
private let place = "local.simpletimer.tests.play"
private func shelf(_ saved: [String: Any] = [:], _ name: String = "") -> UserDefaults {
    let d = UserDefaults(suiteName: place + name)!; d.removePersistentDomain(forName: place + name)
    if !saved.isEmpty { d.setPersistentDomain(saved, forName: place + name) }
    return d
}
private func gone(_ name: String = "") { shelf([:], name).removePersistentDomain(forName: place + name) }
/// Everything in the town as one line, a flag as "!".
private func line(_ t: [(icon: String, flag: Bool, session: Session?)]) -> String { t.map { $0.icon + ($0.flag ? "!" : "") }.joined(separator: " ") }

func savedAndDated() { fromBefore(); backupsOf(); undoing(); trips(); clocks(); everyDay(); cards(); oddOnes(); gone(".b"); gone() }

/// 8.3 and 9.0, opened by this version. What they showed is written down here the way they said it themselves.
private func fromBefore() {
    let town83 = "home tower! school balloon school home wheel tower home tower school! home balloon tower school! bank balloon tower school wheel home! tower school home! castle home! tower balloon school tower school wheel"
    for (v, wore, his, kept) in [("8.3", ["straw", "bow", "glasses", "tone-mint"], ["flower", "bow", "glasses", "party", "scarf", "straw", "santa"], [Theme]()),
                                 ("9.0", ["bow", "glasses", "gold"], ["flower", "bow", "glasses", "party", "scarf", "straw", "medal", "grad", "tophat", "crown", "gold", "witch", "santa"], [.aurora])] {
        let old = older(v), d = shelf(old), g = Game(defaults: d, calendar: ny), n = (old["game.sessions"] as! [Any]).count, now = g.sessions.last!.at.addingTimeInterval(86400)
        g.now = { now }; g.turnSeason()
        check(g.sessions.count, n, "\(v): every session"); check(g.best, n + 1, "\(v): and the one taken away still counted"); check(g.labels.map { [$0.name, $0.icon] }, old["game.labels"] as? [[String]], "\(v): the kinds of work"); check(g.label.name, old["game.label"] as? String, "\(v): the one that was on")
        check(g.goals, old["game.goals"] as? [String: Int], "\(v): the goal of each day"); if v == "8.3" { check(line(g.town), town83, "the town stands as it stood") }; check(g.starter, "home", "\(v): the first home")
        check(g.town.allSatisfy { t in t.session.map { TownScene.piece(t) == TownScene.piece9($0.icon, seconds: $0.seconds, seed: Int($0.at.timeIntervalSince1970)) } ?? true }, true, "\(v): every building looks as it did")
        check(Set(g.wearing.filter { $0 != "santa" }), Set(wore), "\(v): dressed as before"); check(g.have.map(\.id), his, "\(v): all of it is his, once"); check(g.waiting <= 8, true, "\(v): \(g.waiting) presents wait"); if v == "8.3" { check(g.waiting, 2, "a few on the first day and no more") }
        check(g.got, [], "\(v): nothing pops up"); check(g.newPostcard() == nil, true, "\(v): no card of a month from before there were cards"); check(Weekly(defaults: d).kept, kept, "\(v): themes"); check(Theme.named(d.string(forKey: "theme")), .aurora, "\(v): the one that is on")
        check(Aims(defaults: d).records.count, 4, "\(v): what was finished"); let due = Deadlines(defaults: d); due.now = { now }; check(due.coming.map(\.title), ["Final exam"], "\(v): deadlines"); check(g.townNamed, nil, "\(v): no name made up")
        // Opened again, nothing changes and nothing comes twice.
        let once = d.persistentDomain(forName: place)! as NSDictionary; _ = Game(defaults: d, calendar: ny); check(d.persistentDomain(forName: place)! as NSDictionary, once, "\(v): the second time is like the first")
        // One more session: one more building, and all the others where they were.
        let before = g.town.map { TownScene.piece($0).name }, had = g.have.count, boxes = g.waiting; g.label = g.labels[1]; _ = g.finish(worked: 1500)
        check(Array(g.town.map { TownScene.piece($0).name }.prefix(before.count)), before, "\(v): nothing moves"); check(g.town.count, before.count + 1, "\(v): one more"); check(g.got.count <= 2, true, "\(v): not everything at once"); check(g.have.count, had + g.got.count, "\(v): and only what it says"); check(g.waiting - boxes <= 1, true, "\(v): one box at most")
        // Every present there is still comes, and none of them twice.
        while g.waiting > 0, let one = g.nextPresent?.inside.last { g.choose(one) }
        while g.best < 360 { _ = g.finish(worked: 1500); g.got = []; while g.waiting > 0, let one = g.nextPresent?.inside.first { g.choose(one) } }
        check(Set(g.have.map(\.id)).count, g.have.count, "\(v): nothing twice in the end"); check(Set(Gift.pool + Gift.milestones).isSubset(of: Set(g.have)), true, "\(v): and all of it in the end")
        // Everything earned or written that an old version saved is in the copies.
        let settings: Set = ["welcomed", "metPip", "theme", "lastDuration", "presets", "alarm", "holiday", "holiday.now", "pip.noSanta"]
        check(Set(old.keys).subtracting(settings).subtracting(Backups.keys), [], "\(v): all of it is in the backups")
    }
    // The three old choices for the holidays, and a Christmas without the hat.
    for (n, want) in [(0, WorldChoice.year), (1, .christmas), (2, .plain)] { var old = older("8.3"); old["holiday"] = n; check(Game(defaults: shelf(old), calendar: ny).worldChoice, want, "holidays \(n) from before") }
    var bare = older("8.3"); bare["holiday.now"] = "christmas"; bare["pip.noSanta"] = true
    let b = Game(defaults: shelf(bare), calendar: ny); b.now = { at(2026, 12, 25) }; b.turnSeason(); check(b.wearing.contains("santa"), false, "no hat stays no hat"); check(b.wearing.contains("straw"), true, "and the one he chose stays on")
    // Back to 9.0 for a while, and here again: it knows nothing of what is new, and what it kept meanwhile is his.
    let d = shelf(older("9.0")), first = Game(defaults: d, calendar: ny), have = first.have.map(\.id)
    d.set(["santa", "hearts"], forKey: "pip.kept"); let again = Game(defaults: d, calendar: ny)
    check(again.have.map(\.id), have + ["hearts"], "kept in 9.0, kept here"); check(Game(defaults: d, calendar: ny).have.count, have.count + 1, "once"); check(again.opened, first.opened, "and no present for it")
}

/// Going back to a day from any version, and forth again.
private func backupsOf() {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("play-\(UUID().uuidString)"), d = shelf(older("9.0")), copies = Backups(defaults: d, folder: folder)
    defer { try? FileManager.default.removeItem(at: folder) }
    // What 8.3 put there itself: only the keys it knew.
    try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let old = older("8.3"), knew = ["game.sessions", "game.labels", "game.goals", "game.size", "game.best", "game.label", "pip.wearing", "pip.kept", "pip.tone", "town.starter", "themes.kept", "aims", "deadlines"]
    try! PropertyListSerialization.data(fromPropertyList: old.filter { knew.contains($0.key) }, format: .binary, options: 0).write(to: folder.appendingPathComponent("2026-12-09.plist"))
    let g = Game(defaults: d, calendar: ny); g.now = { at(2027, 2, 9) }
    for _ in 0..<5 { _ = g.finish(worked: 1500) }; while g.waiting > 0, let one = g.nextPresent?.inside.first { g.choose(one) }; g.townNamed = "Pip Harbor"; g.remember(g.now())
    let town = line(g.town), have = g.have, looks = g.town.map { TownScene.piece($0).name }; check(copies.keep("2027-02-09"), true, "a copy of today")
    let new = Set(d.persistentDomain(forName: place)!.keys).subtracting(older("9.0").keys); check(new.subtracting(["town.seen", "holiday.now", "world", "guests.back"]).subtracting(Backups.keys), [], "all that is new is in it")
    check(copies.restore(copies.all.last!), true, "back to 8.3"); g.load(); let fresh = Game(defaults: shelf(old, ".b"), calendar: ny)
    check(line(g.town), line(fresh.town), "the town of that day"); check(g.have, fresh.have, "what he had"); check(g.opened, fresh.opened, "and as many presents"); check(g.waiting, fresh.waiting, "as after an update"); check(g.townNamed, nil, "it had no name"); check(g.sessions.allSatisfy { $0.turn == nil }, true, "all in the old look")
    _ = g.finish(worked: 1500); check(g.sessions.last!.turn != nil, true, "the next one in the new")
    check(copies.restore(copies.all.first!), true, "and forth again"); g.load(); check(line(g.town), town, "all there"); check(g.have, have, "with all of his"); check(g.town.map { TownScene.piece($0).name }, looks, "as it looked"); check(g.townNamed, "Pip Harbor", "and its name"); check(g.waiting, 0, "no present a second time")
    // A thought from today is not in yesterday's copy, and not lost over it.
    let t = Thoughts(defaults: d); t.hold("Call the bank"); let held = t.waiting; check(copies.restore(copies.all.last!), true, "back once more"); t.load(); t.keep(held); t.keep(held); check(t.all.map(\.text), ["Call the bank"], "the thought is still held")
}

private func undoing() {
    let g = Game(defaults: shelf(), calendar: ny); var t = at(2027, 5, 3, 9); g.now = { t }
    for _ in 0..<4 { _ = g.finish(worked: 1500); t += 3600 }
    let s = g.sessions[1], i = g.remove(s); g.putBack(s, at: i); g.putBack(s, at: i); check(g.sessions.count, 4, "put back once"); check(g.sessions[1], s, "where it was")
    // A clock that was wrong for a while leaves them out of order, and Undo still knows the place.
    t = at(2031, 1, 1); _ = g.finish(worked: 1500); t = at(2027, 5, 4, 9); for _ in 0..<2 { _ = g.finish(worked: 1500); t += 3600 }
    let last = g.sessions.last!, stood = g.sessions; g.putBack(last, at: g.remove(last)); check(g.sessions, stood, "nothing moves over it")
    let l = g.labels[1]; g.removeLabel(l); g.putBack(l, at: 1); g.putBack(l, at: 1); check(g.labels.count, 3, "a kind of work once")
    // The flag goes to the one it is for, or nowhere.
    g.plantFlag(on: g.sessions[2]); check(g.sessions.map(\.flag), [false, false, true, false, false, false, false], "on its own home"); let away = g.sessions[6]; g.remove(away); g.plantFlag(on: away); check(g.sessions.filter(\.flag).count, 1, "and on nobody else's")
    // Another name for the work in the middle of it, and it still grows.
    let mine = g.sessions.last!; g.rename(g.labels.first { $0.name == mine.label }!, "Thesis"); check(g.grow(mine, to: 3000)?.seconds, 3000, "one session, whatever it is called")
}

/// A day that was finished stays finished, wherever the Mac goes.
private func trips() {
    let d = shelf(), g = Game(defaults: d, calendar: ny); g.now = { at(2027, 3, 1, 13) }
    for day in 1...4 { for h in [13, 15] { g.now = { at(2027, 3, day, h) }; _ = g.finish(worked: 1500) } }
    let town = line(g.town), streak = g.streak; check(g.town.count, 12, "four days with a landmark each"); check(streak, 4, "in a row")
    for c in [zone("Asia/Tokyo"), zone("America/Los_Angeles"), zone("Australia/Sydney"), zone("Pacific/Honolulu")] {
        let there = Game(defaults: d, calendar: c); there.now = { at(2027, 3, 4, 20) }
        check(line(there.town), town, "the same town in \(c.timeZone.identifier)"); check(there.goals.count, 4, "the same days")
    }
    let la = Game(defaults: d, calendar: zone("America/Los_Angeles")); la.now = { at(2027, 3, 4, 23) }; check(la.streak, 4, "and the same streak"); check(la.today.count, 2, "today is still today")
    // While it is open.
    g.now = { at(2027, 3, 5, 1) }; check(g.day(g.now()), "2027-03-04", "one in the morning in New York"); g.moved(to: zone("Asia/Tokyo")); check(g.day(g.now()), "2027-03-05", "is the next day in Tokyo at once"); check(line(g.town), town, "and nothing moves")
    // Over the date line it is the 5th, then the 4th, then the 5th again.
    let line = shelf(), h = Game(defaults: line, calendar: zone("Asia/Tokyo")); h.now = { at(2027, 3, 5, 9, 0, zone("Asia/Tokyo")) }; _ = h.finish(worked: 1500)
    h.moved(to: zone("America/Los_Angeles")); h.now = { at(2027, 3, 4, 19, 0, zone("America/Los_Angeles")) }; _ = h.finish(worked: 1500); h.now = { at(2027, 3, 5, 9, 0, zone("America/Los_Angeles")) }; _ = h.finish(worked: 1500)
    check(h.goalMet, true, "both count for the 5th"); check(h.town.count, 4, "and put up its landmark")
}

/// The night the clocks change, and clocks that are wrong.
private func clocks() {
    for id in ["America/New_York", "Europe/London", "Australia/Sydney", "America/Santiago", "Asia/Kathmandu", "Asia/Tokyo", "Pacific/Kiritimati"] {
        let c = zone(id), g = Game(defaults: shelf(), calendar: c); var d = at(2026, 12, 25, 12, 0, c), wrong: [String] = []
        while d < at(2029, 2, 1, 12, 0, c) {
            let p = c.dateComponents([.year, .month, .day], from: d), name = String(format: "%04d-%02d-%02d", p.year!, p.month!, p.day!), four = c.date(bySettingHour: 4, minute: 0, second: 5, of: d)!, before = c.date(bySettingHour: 3, minute: 59, second: 0, of: d)!
            if g.day(four) != name || g.day(before) == name || g.day(d) != name { wrong.append(name) }
            // The same moment for everything that turns over with the day.
            if Weekly.week(four, in: c.timeZone) != Weekly.week(d, in: c.timeZone) || Daily.on(four, in: c.timeZone) != Daily.on(d, in: c.timeZone) || Daily.on(before, in: c.timeZone) == Daily.on(d, in: c.timeZone) || Moments.on(four, for: [.business], in: c.timeZone) != Moments.on(d, for: [.business], in: c.timeZone) { wrong.append(name + " things") }
            // The seven dots under the town, looked at just after four and late at night.
            for t in [four, d.addingTimeInterval(11 * 3600)] { g.now = { t }; let w = g.week; if g.day(w[6].date) != name || w.map({ c.component(.weekday, from: $0.date) }) != (0..<7).map({ (c.component(.weekday, from: d) + $0) % 7 + 1 }) { wrong.append(name + " week") } }
            d = c.date(byAdding: .day, value: 1, to: d)!
        }
        check(wrong, [], "every day from four to four in \(id)")
    }
    // A clock that ran ahead and was set back in the middle of a day.
    let g = Game(defaults: shelf(), calendar: ny); for t in [at(2027, 4, 6, 9), at(2030, 1, 1), at(2027, 4, 6, 11)] { g.now = { t }; _ = g.finish(worked: 1500) }
    check(g.goalMet, true, "two on the day"); check(g.town.count, 4, "and its landmark, although they do not stand side by side")
}

/// Every day from Christmas 2026 to February 2029, played: something is new on each of them, and nothing goes wrong on the way.
private func everyDay() {
    let g = Game(defaults: shelf(["holiday": 0]), calendar: .current), c = Calendar.current; var d = at(2026, 12, 25, 9, 0, c), last: (Daily, String, World?)?, same: [String] = [], n = 0, worlds = Set<World>(), wore = Set<String>()
    g.now = { d }; g.onBuilt = { [unowned g] in g.remember($0.at) }
    while d < at(2029, 2, 1, 9, 0, c) {
        let v = g.visitors, now = (v.small!, v.guests[0].guest.id, g.world); g.turnSeason()
        let p = c.dateComponents([.month, .day, .weekday], from: d)
        if let last {
            if last.0 == now.0 { same.append("small \(d)") }
            if (last.1 != now.1) != (p.weekday == 2) { same.append("guest \(d)") }
            if (last.2 != now.2) != (p.day == 1 && p.month != 1 || p.day == 2 && p.month == 1) { same.append("world \(d)") }
        }
        if g.weather.world != now.2 || g.hello.isEmpty { same.append("weather \(d)") }
        if n % 9 == 0 { _ = g.finish(worked: 1500); g.got = [] }
        if let w = now.2 { worlds.insert(w) }; wore.formUnion(g.wearing); last = now; n += 1; d = c.date(byAdding: .day, value: 1, to: d)!
    }
    check(same, [], "something new every day, every Monday and every month"); check(n, 769, "all \(n) days"); check(worlds.count, 12, "every world"); check(Set(g.worldsKept), worlds, "each of them kept"); check(g.guestsMet.count, 26, "every guest met"); check(Set(Gift.worlds + Gift.holidays).isSubset(of: Set(g.have)), true, "and what each of them brings")
    // Something for the eye on every one of those days, whatever the hour: what only comes at night or by day is there for part of it.
    for one in Daily.all { check([9, 13, 23].contains { one.here(Weather(at(2027, 5, 5, $0, 0, c), world: .clouds)) }, true, "\(one.id) comes at some hour") }
    // February 29 comes in 2028, and a town begun on it is a year old in the others too.
    let leap = at(2028, 2, 29, 10, 0, c); check(Holiday.birthday(at(2029, 2, 28, 9, 0, c), leap, c), 1, "one on the 28th"); check(Holiday.birthday(at(2029, 3, 1, 9, 0, c), leap, c), nil, "and not a day later"); check(Holiday.birthday(at(2032, 2, 29, 9, 0, c), leap, c), 4, "on the day itself when there is one"); check(Holiday.birthday(at(2032, 2, 28, 9, 0, c), leap, c), nil, "and only then")
}

private func cards() {
    let g = Game(defaults: shelf(["holiday": 0]), calendar: .current), c = Calendar.current; var t = at(2027, 1, 31, 20, 0, c); g.now = { t }; _ = g.newPostcard(); _ = g.finish(worked: 1500)
    t = at(2027, 2, 1, 1, 30, c); _ = g.finish(worked: 1500); t = at(2027, 2, 1, 9, 0, c); let card = g.newPostcard()
    check(card?.month, "2027-01", "half past one belongs to January"); check(card?.weather.world, .lights, "and so does the world on its card"); check(card?.weather.light, .night, "in the light it had")
    t = at(2027, 12, 31, 23, 0, c); _ = g.newPostcard(); _ = g.finish(worked: 1500); t = at(2028, 1, 1, 0, 40, c); _ = g.finish(worked: 1500); t = at(2028, 1, 2, 9, 0, c); let year = g.newPostcard()
    check([year?.title, year?.year], ["December", "2027"], "and New Year's night to December"); check(year?.sessions, 2, "both"); check(year?.weather.newYear, true, "with its fireworks")
}

/// Nothing, one, thousands, and names nobody expected.
private func oddOnes() {
    func took(_ what: String, _ most: Double, _ body: () -> Void) { let t = CACurrentMediaTime(); body(); let ms = (CACurrentMediaTime() - t) * 1000; print(String(format: "  %@: %.0f ms", what, ms)); check(ms < most, true, "\(what) is quick") }
    let none = Game(defaults: shelf(), calendar: ny); none.now = { at(2027, 1, 1) }; check(none.town.count + none.streak + none.waiting, 0, "nothing yet"); check(none.nextLine, "One more session to the next present", "and the first is near"); check(none.postcardNow == nil, true, "no card")
    let start = at(2020, 1, 1).timeIntervalSince1970, all = Game.buildings.map(\.icon)
    let past: [[String: Any]] = (0..<6000).map { ["at": start + Double($0) * 6 * 3600, "s": 1500.0, "label": "Work", "icon": all[$0 % 22], "flag": false] }
    var goals: [String: Int] = [:]; let read = Game(defaults: shelf(), calendar: ny); for p in past { goals[read.day(Date(timeIntervalSince1970: p["at"] as! Double))] = 2 }
    let d = shelf(["game.sessions": past, "game.best": 6000, "game.goals": goals]), g = Game(defaults: d, calendar: ny); g.now = { Date(timeIntervalSince1970: start + 6000 * 6 * 3600) }
    took("a session after 6000", 700) { _ = g.finish(worked: 1500) }
    took("the next", 500) { _ = g.finish(worked: 1500) }
    took("a week, a card and what is near", 500) { _ = g.week; _ = g.postcardNow; _ = g.soon(); _ = g.record(g.sessions.last!) }
    let size = try! PropertyListSerialization.data(fromPropertyList: d.persistentDomain(forName: place)!, format: .binary, options: 0).count; print("  6000 sessions are \(size / 1024) KB"); check(size < 1_200_000, true, "small enough to save each time")
    var t: TownScene?; let things = g.town; check(things.count, 6002 + g.goals.count, "all of it stands")
    took("the first look at a town of \(things.count)", 6000) { t = TownScene(things, best: g.best, size: NSSize(width: 416, height: 420), pip: nil, rising: nil) }; check(t?.buildings.count, things.count, "every one")
    // All of them are above the ground, and so is every street: far back they used to sink into the grass.
    for n in [1, 40, 160, 700, things.count] { let t = TownScene(Array(things.prefix(n)), best: g.best, size: NSSize(width: 416, height: 420), pip: nil, rising: nil), all = t.buildings[0].layer.superlayer!.sublayers!
        check(t.buildings.map(\.layer.zPosition).min()! > t.under - 249, true, "\(n) buildings, none under the grass"); check(all.filter { !($0 is CAShapeLayer) && $0.zPosition < t.under - 695 }.count, 0, "\(n): and no street") }
    // The last thing there is, with presents still waiting.
    while g.waiting > 1, let one = g.nextPresent?.inside.first { g.choose(one) }; check(g.nextPresent?.inside.count, 1, "the last box has one thing in it"); g.choose(g.nextPresent!.inside[0]); check(g.waiting, 0, "then there are none"); check(g.nextPresent == nil, true, "and none to come"); check(g.presentIn, nil, "so none is promised"); _ = g.finish(worked: 1500); check(g.came, false, "or brought"); check(g.nextLine, "6003 sessions together", "it just counts")
    // Names and buildings nobody knows.
    for (i, name) in ["🏴‍☠️", "a\u{0301}\u{0302}bc", "\"quotes\" & <tags>", "break", "25", "%@ %d", "مرحبا", String(repeating: "x", count: 400), "\n"].enumerated() {
        let d = shelf(["game.labels": [[name, "nosuchthing"]], "game.sessions": [["at": start, "s": 1500.0, "label": name, "icon": "nosuchthing"], ["at": "what", "s": 3], ["at": start + 60, "s": 900.0]], "game.label": name]), g = Game(defaults: d, calendar: ny); g.now = { at(2020, 1, 1, 13) }
        check(g.labels, [Label(name: name, icon: "home")], "name \(i) is kept, with a home"); check(g.sessions.count, 2, "\(i): what can be read"); check(g.finish(worked: 1500)?.label, name, "\(i): and goes on"); check(Game(defaults: d, calendar: ny).sessions.count, 3, "\(i): saved"); check(TownArt.image(TownScene.piece(g.town[0]).name, Weather()) != nil, true, "\(i): with a picture")
    }
    for name in ["  ", "", "\n"] { let g = Game(defaults: shelf(), calendar: ny); g.addLabel(name); check(g.labels.count, 3, "no name, no label") }
}

/// The whole app, with its windows only on paper.
func playing(_ d: AppDelegate) {
    let g = d.game, clock = g.now, t = d.today, c = Calendar.current
    defer { g.now = clock; t.window?.close(); d.settings.window?.close(); d.clockChanged(); for k in Backups.keys { d.defaults.removeObject(forKey: k) }; g.load(); d.model.reset() }
    func all<T: NSView>(_: T.Type, _ v: NSView?) -> [T] { guard let v else { return [] }; return ((v as? T).map { [$0] } ?? []) + v.subviews.flatMap { all(T.self, $0) } }
    func says(_ s: String) -> Bool { all(NSTextField.self, t.window?.contentView).contains { $0.stringValue == s } }
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("playing-\(UUID().uuidString)"), copies = Backups(defaults: d.defaults, folder: folder); defer { try? FileManager.default.removeItem(at: folder) }
    d.model.reset(); for k in Backups.keys { d.defaults.removeObject(forKey: k) }; g.load(); g.now = { at(2027, 1, 28, 10, 0, c) }; d.clockChanged()
    for _ in 0..<3 { _ = g.finish(worked: 1500) }; g.got = []; g.came = false; check(copies.keep("2027-01-28"), true, "a copy")
    // Removed, gone back to the copy, and then Undo: it is there once.
    t.show(takeFocus: false); let s = g.sessions[1]; let street = all(StreetView.self, t.window?.contentView).first; street?.onRemove(s); check(g.sessions.count, 2, "taken away in Today"); check(says("Removed"), true, "and it can be undone")
    d.settings.show(takeFocus: false); d.thoughts.hold("Call the bank"); d.defaults.set(true, forKey: "askedFocus")
    check(copies.restore(copies.all[0]), true, "the copy"); d.reload(); check(g.sessions.count, 3, "all three"); check(says("Removed"), false, "nothing left to undo"); t.putBack(); check(g.sessions.count, 3, "and Undo gives nothing twice"); check(d.thoughts.waiting.map(\.text), ["Call the bank"], "the thought is still held"); d.thoughts.clearAll()
    // In the middle of one with something to finish: the timer goes on, and it counts once, for what is there now.
    d.startTimer(1500, remember: false, aim: "Outline the essay"); check(copies.restore(copies.all[0]), true, "again, in the middle"); d.reload(); check(d.model.running, true, "the timer runs on"); check(d.aims.now?.text, "Outline the essay", "for the same thing"); d.resetTimer(); check(g.sessions.count, 3, "too short to count")
    // Two windows that show the same thing.
    let worlds = { all(NSPopUpButton.self, d.settings.window?.contentView).first { $0.accessibilityLabel() == "World" }?.titleOfSelectedItem }
    d.settings.show(takeFocus: false); check(worlds(), "Changes with the year", "the World row"); d.setWorld(.plain); check(worlds(), "Plain", "follows the town's menu"); d.setWorld(.year); d.settings.window?.close()
    // Left open over the end of a month: the card comes in the morning, and the new world with it.
    t.show(takeFocus: false); t.card.map { _ in all(BubbleButton.self, t.window?.contentView).first { $0.title == "Done" }?.fire() }; check(t.card == nil, true, "an ordinary page"); g.now = { at(2027, 2, 1, 3, 59, c) }; d.newDay(); check(t.card == nil, true, "not before four"); g.now = { at(2027, 2, 1, 4, 0, c).addingTimeInterval(5) }; d.newDay()
    check(t.card?.month, "2027-01", "January's card by itself"); check(g.newPostcard() == nil, true, "once")
    t.show(takeFocus: false); check(t.card?.month, "2027-01", "asked for from the menu, it is still up"); t.show(takeFocus: false, built: true); check(t.card == nil, true, "something finished goes first"); t.window?.close(); t.show(takeFocus: false); check(t.card?.month, "2027-01", "and then it comes"); t.window?.close(); t.show(takeFocus: false); check(t.card == nil, true, "then the page again")
    // Every day after that, open all the time and never started again.
    t.open(.town); var stale: [String] = [], day = at(2027, 2, 2, 4, 0, c), n = 0
    func town() -> TownScene? { all(TownScene.self, t.window?.contentView).last }
    while n < 60 { let four = day.addingTimeInterval(5); g.now = { four }; d.newDay(); if town()?.visitors.small != Daily.on(day) || town()?.visitors.guests.first?.guest != Guest.now(day) || town()?.weather.world != World.on(day) { stale.append("\(day)") }; day = c.date(byAdding: .day, value: 1, to: day)!; n += 1 }
    check(stale, [], "sixty days with the window open"); let was = town(); d.newDay(); check(town() === was, true, "and nothing is drawn again for nothing")
    // It gets dark over an open town.
    let sun = Weather.clock; defer { Weather.clock = sun }; for (h, light) in [(13, Weather.Light.day), (23, .night)] { Weather.clock = { at(2027, 4, 2, h, 0, c) }; d.newDay(); check(town()?.weather.light, light, "the light at \(h)") }
    // Straight from 8.3 on Christmas Day, with nothing said about it, and the first of January after that.
    t.window?.close(); for k in Backups.keys + ["postcard.month"] { d.defaults.removeObject(forKey: k) }
    for (k, v) in older("8.3") where Backups.keys.contains(k) { d.defaults.set(v, forKey: k) }
    g.now = { at(2026, 12, 25, 10, 0, c) }; g.load(); d.aims.load(); d.newDay(); t.show(takeFocus: false); check(t.card == nil, true, "no card on the first day"); check(g.got, [], "and nothing given"); check(g.sessions.count, 23, "all 23 are here"); t.window?.close()
    g.now = { at(2027, 1, 1, 10, 0, c) }; d.newDay(); t.show(takeFocus: false); check(t.card?.month, "2026-12", "December's card in January"); check(t.card?.sessions, g.sessions.filter { g.day(of: $0).hasPrefix("2026-12") }.count, "with all of December on it"); t.window?.close()
    // Somewhere else in the world.
    let noon = at(2027, 5, 5, 12, 0, c); g.now = { noon }; g.moved(to: zone("Pacific/Kiritimati")); let there = g.day(g.now()); d.clockChanged(); check(g.calendar.timeZone, .current, "back where the Mac is"); check(g.day(g.now()) != there, true, "with the day it is here")
}

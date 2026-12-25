import AppKit

/// The town's year: which world, guest and small thing there is on a day, what can be picked, and that everything in it can be found with a tap.
func townYear() {
    func zone(_ id: String) -> Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: id)!; return c }
    let ny = zone("America/New_York")
    func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0, _ c: Calendar? = nil) -> Date { let c = c ?? ny; return c.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))! }

    // Worlds. They turn at midnight, like holidays.
    let year = World.allCases
    for y in 2026...2032 { for (i, w) in year.enumerated() {
        let last = ny.range(of: .day, in: .month, for: at(y, i + 1, 1))!.count
        check(World.on(at(y, i + 1, i == 0 ? 2 : 1, 0, 0), ny), w, "\(w) opens in \(y)"); check(World.on(at(y, i + 1, last, 23, 59), ny), w, "and stays to the end")
    } }
    check(World.on(at(2027, 1, 1, 0, 0), ny), .christmas, "New Year's Day is still Christmas"); check(World.on(at(2027, 1, 1, 23, 59), ny), .christmas, "all of it"); check(World.on(at(2027, 1, 2, 0, 0), ny), .lights, "and January 2 is not")
    check(World.on(at(2028, 2, 29), ny), .sweets, "a leap day"); check(World.on(at(2028, 3, 1, 0, 0), ny), .puddles, "and the day after"); check(World.on(at(2026, 12, 31, 23, 59), ny), .christmas, "the last minute of the year")
    for c in [zone("Pacific/Kiritimati"), zone("Pacific/Pago_Pago"), zone("Asia/Kolkata")] { check(World.on(at(2027, 4, 1, 0, 0, c), c), .bloom, "midnight in \(c.timeZone.identifier)"); check(World.on(at(2027, 3, 31, 23, 59, c), c), .puddles, "and a minute before") }
    var buddhist = Calendar(identifier: .buddhist); buddhist.timeZone = ny.timeZone; check(World.on(at(2027, 6, 5), buddhist), .beach, "whatever calendar the Mac has")
    check((1...31).compactMap { World.opens(at(2027, 1, $0), ny) }, [.lights], "one first day in January"); check((0..<365).compactMap { World.opens(ny.date(byAdding: .day, value: $0, to: at(2027, 1, 2))!, ny) }, year, "and each opens once a year")
    for w in year { check(w.day.count, 4, "a sky in \(w)"); check(w.hello.contains("!") || w.hello.contains("\u{2014}"), false, "a calm hello in \(w)") }
    let wet = { (w: World, m: Int) in (1...28).filter { Weather(at(2027, m, $0), calendar: ny, world: w).rain }.count }
    check((10...18).contains(wet(.puddles, 3)), true, "rain on about half the days: \(wet(.puddles, 3))"); check([World.moon, .clouds, .beach, .lights, .christmas].allSatisfy { wet($0, 6) == 0 }, true, "and never on the moon")
    check((2...28).filter { Weather(at(2027, 3, $0), calendar: ny, world: .puddles).bow }.allSatisfy { d in let was = Weather(at(2027, 3, d - 1), calendar: ny, world: .puddles).rain; return was && !Weather(at(2027, 3, d), calendar: ny, world: .puddles).rain }, true, "a rainbow the day after rain")

    // Guests. Weeks turn on Monday at four.
    for c in [ny, zone("Asia/Tokyo"), zone("Pacific/Pago_Pago"), zone("Europe/London")] {
        let z = c.timeZone, a = Guest.now(at(2027, 1, 4, 4, 0, c), in: z)
        check(a != Guest.now(at(2027, 1, 4, 3, 59, c), in: z), true, "someone new on Monday at four in \(z.identifier)"); check(Guest.now(at(2027, 1, 11, 3, 59, c), in: z), a, "here until the next one"); check(Guest.now(at(2027, 1, 11, 4, 0, c), in: z) != a, true, "and then gone")
    }
    var weeks: [String] = [], d = at(2026, 12, 21)
    for _ in 0..<520 { weeks.append(Guest.now(d, in: ny.timeZone).id); check(Guest.now(ny.date(byAdding: .day, value: 6, to: d)!, in: ny.timeZone).id, weeks.last!, "Monday to Sunday"); d = ny.date(byAdding: .day, value: 7, to: d)! }
    check(Set(weeks.prefix(26)).count, 26, "everyone comes before one comes again"); check(weeks.indices.allSatisfy { i in !weeks[(i + 1)..<min(weeks.count, i + 20)].contains(weeks[i]) }, true, "not twice in 20 weeks"); check(Set(Guest.all.map(\.id)).count, 26, "26 of them")
    let who = Guest.all[2]
    check(who.line(at(2027, 1, 9), in: ny.timeZone), "A narwhal. Here through Sunday.", "on a Saturday"); check(who.line(at(2027, 1, 10), in: ny.timeZone), "A narwhal. Here through today.", "on Sunday")
    check(who.line(at(2027, 1, 11, 3, 30), in: ny.timeZone), "A narwhal. Here through today.", "and that night"); check(who.line(at(2027, 1, 11, 4), in: ny.timeZone), "A narwhal. Here through Sunday.", "Monday"); check(who.line(at(2027, 1, 11), in: ny.timeZone, back: true), "A narwhal. Back for a visit.", "asked back")

    // Small days. They turn at four too, and all thirty come before one comes again.
    check(Daily.all.count, 30, "thirty"); check(Set(Daily.all.map(\.id)).count, 30, "all different"); check(Set(Daily.all.map(\.line)).count, 30, "and so are their lines")
    check(Daily.all.allSatisfy { $0.line.count <= 34 && !$0.line.contains("!") && !$0.line.contains("\u{2014}") }, true, "short and calm")
    for c in [ny, zone("Asia/Tokyo"), zone("Pacific/Pago_Pago")] {
        let z = c.timeZone, a = Daily.on(at(2027, 3, 14, 4, 0, c), in: z)
        check(Daily.on(at(2027, 3, 15, 3, 59, c), in: z), a, "all day and the night after in \(z.identifier)"); check(Daily.on(at(2027, 3, 15, 4, 0, c), in: z) != a, true, "then the next"); check(Daily.on(at(2027, 3, 14, 3, 59, c), in: z) != a, true, "and not before")
    }
    for (m, d) in [(3, 14), (11, 7)] { check(Daily.on(at(2027, m, d, 3, 30), in: ny.timeZone), Daily.on(at(2027, m, d - 1), in: ny.timeZone), "the night the clock changes"); check(Daily.on(at(2027, m, d, 4), in: ny.timeZone), Daily.on(at(2027, m, d, 20), in: ny.timeZone), "and from four that day") }
    var days: [String] = []; d = at(2026, 12, 24)
    for _ in 0..<1200 { days.append(Daily.on(d, in: ny.timeZone).id); d = ny.date(byAdding: .day, value: 1, to: d)! }
    check(stride(from: 0, to: 1200, by: 30).allSatisfy { Set(days[$0..<($0 + 30)]).count == 30 }, true, "all thirty, then again"); check(zip(days, days.dropFirst()).allSatisfy { $0 != $1 }, true, "never two days running"); check(Daily.on(at(2020, 1, 1), in: ny.timeZone).id.isEmpty, false, "a Mac with the wrong year")

    // What is saved, and what can be picked.
    let id = "local.simpletimer.tests.year", s = UserDefaults(suiteName: id)!; s.removePersistentDomain(forName: id); defer { s.removePersistentDomain(forName: id) }
    let g = Game(defaults: s); g.now = { at(2027, 6, 9) }
    check(g.worldChoice, .year, "changes with the year at first"); check(g.world, .beach, "June"); check(g.worldChoices.map(\.title), ["Changes with the year", "Always Christmas", "Plain"], "nothing about what is to come")
    s.set(1, forKey: "holiday"); check(g.worldChoice, .christmas, "an old Always Christmas"); check(g.world, .christmas, "is the Christmas world"); check(g.holiday, .christmas, "with all of it")
    s.set(2, forKey: "holiday"); check(g.worldChoice, .plain, "an old Off"); check(g.world == nil && g.holiday == nil, true, "is only the seasons"); s.set(0, forKey: "holiday"); check(g.worldChoice, .year, "an old On the day")
    s.set("nowhere", forKey: "world"); check(g.worldChoice, .year, "a world there never was"); s.removeObject(forKey: "world")
    g.remember(g.now()); check(g.worldsKept, [.beach], "one session keeps it"); check(g.guestsMet, [Guest.now(g.now())], "and meets the guest"); g.remember(g.now()); check(g.worldsKept.count + g.guestsMet.count, 2, "once")
    g.now = { at(2027, 7, 9) }; g.remember(g.now()); check(g.worldChoices, [.year, .world(.beach), .world(.camp), .christmas, .plain], "in the order of the year")
    g.worldChoice = .world(.beach); check(g.world, .beach, "beach in July"); check(s.integer(forKey: "holiday"), 0, "saved next to the old one"); check(Game(defaults: s).worldChoice, .world(.beach), "and kept")
    g.worldChoice = .plain; g.now = { at(2027, 8, 9) }; g.remember(g.now()); check(g.worldsKept, [.beach, .camp], "a world you have not seen stays a surprise"); check(s.string(forKey: "world"), nil, "nothing left of the last one")
    g.worldChoice = .christmas; g.remember(g.now()); check(g.worldChoices.filter { $0.title.contains("Christmas") }.count, 1, "Christmas is there once"); g.worldChoice = .year
    let met = g.guestsMet.first { $0 != Guest.now(g.now()) }!; g.guestBack = met; check(g.guests.map(\.guest), [Guest.now(g.now()), met], "someone back next to this week's"); check(g.guests[1].line.hasSuffix("Back for a visit."), true, "and says so")
    g.guestBack = Guest.all.first { !g.guestsMet.contains($0) }; check(g.guestBack == nil, true, "nobody you never met"); g.guestBack = Guest.now(g.now()); check(g.guests.count, 1, "nobody twice"); g.guestBack = nil

    // A real day takes the small one's place.
    check(g.visitors.small, Daily.on(g.now()), "the small thing"); let was = Daily.moment; defer { Daily.moment = was }
    let real = Moment(id: "x", topic: .business, date: Date(), line: "Something real happened today.", link: URL(string: "https://www.example.com/a")!, look: .bunting)
    Daily.moment = { _ in real }; check(g.visitors.small == nil && g.visitors.moment == real, true, "a real day goes first"); check(Moment.Look(rawValue: "banner"), .banner, "looks go by name")

    // The menu.
    let mid = UserDefaults(suiteName: id + ".menu")!, m = Game(defaults: mid); mid.removePersistentDomain(forName: id + ".menu"); defer { mid.removePersistentDomain(forName: id + ".menu") }
    check(TownMenu.guestBook(m) { _ in } == nil, true, "no guest book while it is empty"); m.meet(who); let book = TownMenu.guestBook(m) { _ in }!
    check(book.submenu!.items.map(\.title), ["A narwhal"], "only who you met"); check(book.submenu!.items[0].image != nil, true, "with a picture")
    check(TownMenu.world(m) { _ in }.submenu!.items.filter { !$0.isSeparatorItem }.map(\.title), ["Changes with the Year", "Always Christmas", "Plain"], "the menu says no more than that")

    findAll()
}

/// Everyone and everything can be tapped and says its line, in towns of every size, and there is a picture of all of it or something in its place.
private func findAll() {
    let size = NSSize(width: 416, height: 420), was = Stage.moves; Stage.moves = false; defer { Stage.moves = was }
    func scene(_ w: World, _ light: String, _ n: Int, _ v: Visitors) -> TownScene {
        let t = someDay(2027, World.allCases.firstIndex(of: w)! + 1, 15, light)
        return TownScene(someTown(n), best: n, size: size, weather: Weather(t, holiday: w == .christmas ? .christmas : nil, world: w), pip: Pip.picture(.happy, []), rising: nil, visitors: v)
    }
    /// Somewhere on it a tap gives its line.
    func says(_ t: TownScene, _ line: String) -> Bool {
        for f in t.found where f.line == line {
            let r = t.frame(of: f), all = r.insetBy(dx: min(0, (r.width - 28) / 2), dy: min(0, (r.height - 28) / 2)).intersection(t.bounds.insetBy(dx: 4, dy: 4))
            guard !all.isNull else { continue }
            for i in 1..<12 { for j in 1..<12 { t.tap(CGPoint(x: all.minX + all.width * CGFloat(i) / 12, y: all.minY + all.height * CGFloat(j) / 12)); if t.saying?.hasPrefix(line) == true { return true } } }
        }
        return false
    }
    for (i, d) in Daily.all.enumerated() { for w in World.allCases { for n in [0, 23, 90] {
        let light = d.when == .night ? "night" : "day", t = scene(w, light, n, Visitors(small: d))
        check(says(t, d.line(t.weather)), true, "\(d.id) can be found in \(w) with \(n)")
        // Also with two guests in front, who take turns.
        let who = (0..<2).map { k in Visitors.Stay(guest: Guest.all.filter { $0.place == (n == 23 ? .sea : .land) }[(i + k * 3) % 7], line: "Me.") }
        check(says(scene(w, light, max(2, n), Visitors(guests: who, small: d)), d.line(t.weather)), true, "\(d.id) can be found in \(w) with \(n) and \(who.map(\.guest.id))")
        guard d.when != .always, w != .moon, n == 23, i % 3 == 0 else { continue }
        check(scene(w, light == "day" ? "night" : "day", n, Visitors(small: d)).found.contains { $0.line == d.line }, false, "\(d.id) is only there at its time")
    } } }
    for g in Guest.all { check(TownArt.image(g.art, Weather(someDay(2027, 6, 5))) != nil, true, "a picture of \(g.id)"); for w in [World.beach, .moon, .clouds, .railway, .lights] { for n in [2, 90] {
        let stay = [Visitors.Stay(guest: g, line: "Me."), .init(guest: Guest.all.first { $0 != g }!, line: "And me.")]
        let t = scene(w, "day", n, Visitors(guests: stay)); check(says(t, "Me."), true, "\(g.id) says something in \(w) with \(n)")
        let second = scene(w, "day", n, Visitors(guests: stay.reversed())); check(says(second, "Me."), true, "and as the second one")
    } } }
    for look in [Moment.Look.bunting, .lights, .banner] { for n in [0, 23] { for light in ["day", "night"] { for w in [World.moon, .clouds, .camp] {
        let t = scene(w, light, n, Visitors(moment: Moment(id: "x", topic: .business, date: Date(), line: "One line.", link: URL(string: "https://www.example.com/a")!, look: look))); var went: URL?
        t.open = { went = $0 }
        check(says(t, "One line."), true, "\(look) can be found with \(n) in \(w)"); check(t.source, "www.example.com", "and says where it is from"); check(went == nil, true, "one tap opens nothing")
        let b = t.subviews.first { !$0.isHidden }!.frame; t.tap(CGPoint(x: b.midX, y: b.midY)); check(went?.absoluteString, "https://www.example.com/a", "a tap on the line goes there")
    } } } }
    // How much there is on the screen in a very big town, and how long it takes to put up.
    func count(_ l: CALayer) -> Int { 1 + (l.sublayers ?? []).map(count).reduce(0, +) }
    var most = 0, slowest = 0.0, plain = 0
    for w in World.allCases + [] {
        let start = CACurrentMediaTime(), t = scene(w, "night", 300, Visitors(guests: [.init(guest: Guest.all[0], line: ""), .init(guest: Guest.all[20], line: "")], small: Daily.all[1]))
        slowest = max(slowest, CACurrentMediaTime() - start); most = max(most, count(t.layer!))
    }
    plain = count(TownScene(someTown(300), best: 300, size: size, weather: Weather(someDay(2027, 7, 15, "night")), pip: nil, rising: nil).layer!)
    print("300 buildings: at most \(most) layers, \(plain) without a world, \(Int(slowest * 1000)) ms to put up")
    check(most < plain + 220, true, "not much more than before: \(most) and \(plain)")
}

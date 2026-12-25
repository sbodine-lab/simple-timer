import AppKit

/// What stands keeps its look, every kind of building has its colors and a grand one, and every landmark is written down.
func buildings() {
    // How version 9 chose, spelled out.
    for (icon, minutes, seed, name, scale) in [("tower", 15, 0, "tower", 0.82), ("tower", 25, 3, "tower", 1), ("tower", 25, 4, "tower", 1.16), ("tower", 45, 0, "tower", 1.16), ("castle", 15, 4, "castle", 0.82), ("home", 15, 2, "cottage-h", 1), ("home", 25, 1, "home-b", 1),
                                               ("home", 25, 9, "villa", 1), ("home", 45, 2, "villa-h", 1), ("bank", 15, 1, "branch", 1), ("bank", 25, 4, "hq", 1), ("bank", 25, 5, "bank", 1), ("school", 15, 1, "schoolhouse", 1), ("school", 50, 1, "campus", 1)] {
        let p = TownScene.piece9(icon, seconds: Double(minutes) * 60, seed: seed); check(p.name, name, "9.0: \(icon), \(minutes) min, \(seed)"); check(p.scale, scale, "9.0: how big")
    }
    for (icon, minutes, seed, name, scale) in [("tower", 15, 0, "tower", 0.82), ("tower", 15, 1, "tower-b", 0.82), ("tower", 25, 2, "tower-c", 1), ("tower", 25, 4, "tower-b", 1), ("tower", 45, 1, "tower-l", 1), ("home", 25, 2, "home-h", 1), ("home", 45, 1, "villa-b", 1), ("bank", 45, 1, "hq-b", 1), ("school", 15, 2, "schoolhouse-c", 1)] {
        let p = TownScene.piece(icon, seconds: Double(minutes) * 60, seed: seed); check(p.name, name, "now: \(icon), \(minutes) min, \(seed)"); check(p.scale, scale, "now: how big")
    }
    // Every one of them has its pictures, for every light and season, as wide as the town thinks they are.
    var names = Set(DaySize.landmarks)
    for (icon, _) in Game.buildings { for minutes in [15, 25, 45] { for seed in 0..<3 { names.insert(TownScene.piece(icon, seconds: Double(minutes) * 60, seed: seed).name) } } }
    for n in names.sorted() { for k in ["", "~n", "~s", "~sn"] {
        let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: "Art/town/\(n)\(k).png") as CFURL, nil), p = s.flatMap { CGImageSourceCopyPropertiesAtIndex($0, 0, nil) as? [CFString: Any] }
        check(abs(Double(p?[kCGImagePropertyPixelWidth] as? Int ?? 0) - TownArt.span(n) * 124) <= 2, true, "a picture of \(n)\(k), as wide as it should be")
    } }
    for l in DaySize.landmarks { check(Icon.image(l).size.width > 1, true, "an icon of \(l)") }

    // A town from version 9: three finished days, and one that was not.
    let id = "local.simpletimer.tests.buildings", d = UserDefaults(suiteName: id)!
    d.removePersistentDomain(forName: id); defer { d.removePersistentDomain(forName: id) }
    let noon = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: Date())!
    func at(_ ago: Int, _ n: Int = 0) -> Date { noon.addingTimeInterval(Double(-ago) * 86400 + Double(n) * 1800) }
    func day(_ ago: Int) -> String { Game(defaults: d).day(at(ago)) }
    let old = [(30, 2), (29, 2), (28, 1), (27, 2)].flatMap { ago, n in (0..<n).map { at(ago, $0) } }
    d.set(old.map { ["at": $0.timeIntervalSince1970, "s": 1500.0, "label": "Work", "icon": "tower"] as [String: Any] }, forKey: "game.sessions")
    d.set(Dictionary(uniqueKeysWithValues: [30, 29, 28, 27].map { (day($0), 2) }), forKey: "game.goals")
    d.set(at(26).timeIntervalSince1970, forKey: "town.since10") // the day version 10 came
    let g = Game(defaults: d), stood = g.town.map { "\($0.icon) \(TownScene.piece($0))" }
    func landmarks() -> [String] { g.town.filter { $0.session == nil }.map(\.icon) }
    check(landmarks(), ["balloon", "wheel", "castle"], "the three from before"); check(g.sessions.allSatisfy { $0.turn == nil }, true, "nothing new about the old ones")
    check(old.map { TownScene.piece9("tower", seconds: 1500, seed: Int($0.timeIntervalSince1970)).scale }, g.town.compactMap { t in t.session.map { _ in TownScene.piece(t).scale } }, "each as big as it was")
    // Then ten days of version 10.
    var ago = 20
    func work(_ n: Int, _ size: DaySize? = nil) { for i in 0..<n { g.now = { at(ago, i) }; if i == 0, let size { g.size = size }; _ = g.finish(worked: 1500, label: Label(name: "Work", icon: "tower")) } }
    for _ in 0..<10 { check(g.prizeAhead(at(ago)), true, "what is coming is what comes"); work(2, .light); ago -= 1 }
    check(Array(landmarks().dropFirst(3)), ["windmill", "fountain", "carousel", "treehouse", "clocktower", "balloon", "wheel", "castle", "windmill", "fountain"], "all eight before one comes again")
    check(Array(g.town.map { "\($0.icon) \(TownScene.piece($0))" }.prefix(stood.count)), stood, "and what stood still stands")
    check(g.sessions.suffix(20).prefix(4).map { TownScene.piece(($0.icon, false, $0)).name }, ["tower-b", "tower-c", "tower", "tower-b"], "the colors take turns, on from the seventh")
    // Undoing, restoring, starting again, and a bigger day.
    let all = landmarks(), last = g.sessions.last!, looks = g.town.map { TownScene.piece($0).name }
    g.remove(last); check(landmarks(), Array(all.dropLast()), "one less, and the day is not done"); g.putBack(last); check(landmarks(), all, "back as it was")
    let first = g.sessions[0]; g.remove(first); g.putBack(first); check(g.town.map { TownScene.piece($0).name }, looks, "also from the very start")
    g.load(); check(landmarks(), all, "kept"); check(g.town.map { TownScene.piece($0).name }, looks, "colors too"); check(d.double(forKey: "town.since10"), at(26).timeIntervalSince1970, "the day is only set once")
    ago = 1; work(2, .light); let mine = landmarks().last!; check(g.prize, mine, "today's own"); g.size = .medium; check(landmarks().count, all.count, "a bigger day is not done yet"); work(2); check(landmarks().last, mine, "and then puts up the same"); check(g.prize, mine, "as it says")
    ago = 0; g.now = { at(0) }; g.size = .heavy; for i in 0..<3 { g.now = { at(0, i) }; _ = g.finish(worked: 1500) }; let n = landmarks().count; g.size = .light; check(landmarks().count, n + 1, "a smaller day can be done at once"); check(g.town.count, g.sessions.count + n + 1, "with one landmark")
    // The day version 10 comes, with the goal met before it did.
    d.removePersistentDomain(forName: id)
    d.set([at(1), at(1, 1), at(0), at(0, 1)].map { ["at": $0.timeIntervalSince1970, "s": 1500.0, "label": "Work", "icon": "tower"] as [String: Any] }, forKey: "game.sessions"); d.set([day(1): 2, day(0): 2], forKey: "game.goals"); d.set(at(0, 2).timeIntervalSince1970, forKey: "town.since10")
    let same = Game(defaults: d); same.now = { at(0, 3) }; check(same.prize, "wheel", "today's landmark is the one that stands"); _ = same.finish(worked: 1500, label: Label(name: "Work", icon: "tower"))
    check(same.town.map(\.icon), ["tower", "tower", "balloon", "tower", "tower", "wheel", "tower"], "and one more session leaves it there"); check(same.sessions.map(\.turn), [nil, nil, nil, nil, 4], "only the new one has a turn"); check(d.object(forKey: "game.prizes") == nil, true, "nothing written down for it")
    // An empty town, on its first day.
    d.removePersistentDomain(forName: id); let new = Game(defaults: d); check(abs(d.double(forKey: "town.since10") - Date().timeIntervalSince1970) < 5, true, "from now on"); check(new.prize, "balloon", "the first landmark")
    for k in ["game.prizes", "town.since10"] { check(Backups.keys.contains(k), true, "\(k) is backed up") }
}

private extension Game {
    /// Whether what `prize` promises before a day's work is what stands after it, tried on a copy.
    func prizeAhead(_ date: Date) -> Bool {
        let id = "local.simpletimer.tests.ahead", d = UserDefaults(suiteName: id)!; d.removePersistentDomain(forName: id); defer { d.removePersistentDomain(forName: id) }
        for k in Backups.keys { d.set(store.object(forKey: k), forKey: k) }
        let g = Game(defaults: d); g.now = { date }; g.size = .light
        let said = g.prize
        for i in 0..<2 { g.now = { date.addingTimeInterval(Double(i) * 60) }; _ = g.finish(worked: 1500) }
        return g.town.last { $0.session == nil }?.icon == said && g.prize == said
    }
}

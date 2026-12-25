import AppKit

// Presents, the wardrobe and what Pip does at the end of a session.

/// A game of its own, on a day with a plain calendar unless told otherwise.
private func fresh(_ name: String, _ more: [String: Any] = [:]) -> Game {
    let id = "local.simpletimer.tests." + name, d = UserDefaults(suiteName: id)!
    d.removePersistentDomain(forName: id)
    d.set(2, forKey: "holiday") // no seasons
    for (k, v) in more { d.set(v, forKey: k) }
    return Game(defaults: d)
}
private func forget(_ name: String) { UserDefaults(suiteName: "local.simpletimer.tests." + name)!.removePersistentDomain(forName: "local.simpletimer.tests." + name) }
private func day(_ y: Int, _ m: Int, _ d: Int) -> Date { Calendar.current.date(from: DateComponents(year: y, month: m, day: d, hour: 12))! }
/// Saved sessions, one of each building in turn, so none gets to five before there are 110.
private func past(_ n: Int, icon: String? = nil) -> [[String: Any]] {
    let all = Game.buildings.map(\.icon)
    return (0..<n).map { ["at": day(2026, 1, 1).timeIntervalSince1970 + Double($0) * 7200, "s": 1500.0, "label": "Work", "icon": icon ?? all[$0 % all.count]] }
}

func rewards() {
    check(Game(defaults: UserDefaults(suiteName: "local.simpletimer.tests.reward")!).worldChoice, .year, "seasons are on unless switched off")
    let off = fresh("reward"); check(off.worldChoice, .plain, "the plain calendar of these tests")
    // The catalog.
    let all = Gift.everything
    check(Set(all.map(\.id)).count, all.count, "every id once"); check(Gift.pool.count, 42, "in the pool"); check(all.count, Gift.pool.count + 3 + 20 + 12 + 3, "all there is")
    check(Gift.presents.count, 45, "45 presents"); check(Array(Gift.presents.prefix(20)), [1, 2, 4, 6, 9, 12, 16, 20, 25, 30, 36, 42, 49, 56, 64, 72, 81, 90, 100, 110], "close together at first"); check(Gift.presents.last, 360, "the last at 360")
    check(Set(Gift.work.compactMap { g in if case .work(let b) = g.from { b } else { nil } }).isSubset(of: Set(Game.buildings.map(\.icon))), true, "work gifts come from buildings there are")
    for g in all { for p in g.pictures(eyes: true) { check(Icon.cut([p], 8) != nil, true, "a picture \(p)") } }
    for t in Pip.Tone.allCases { check(Icon.cut([(t.mark.first ?? "pip") + "-body"], 8) != nil, true, "a ball in \(t)") }
    check(Gift.of("cape")!.a, "a cape", "a"); check(Gift.of("orange")!.a, "a coat of orange peel", "a coat"); check(Gift.of("earmuffs")!.name, "Earmuffs", "one word on a tile"); check(Gift.of("tennis")!.hooray, "Pip is a tennis ball!", "a ball"); check(Gift.of("eight")!.hooray, "Pip is an eight ball!", "an"); check(Gift.of("cape")!.hooray, "Pip got a cape!", "a thing"); check(Gift.gold.hooray, "Pip turned gold!", "gold")
    for g in all { check(g.hooray.contains("—") || g.title.contains("  "), false, "plain words for \(g.id)") }

    // Every count to 400, always opening what is there and taking the first or the second in turn.
    for take in 0..<3 {
        let g = fresh("reward\(take)", ["game.labels": Game.buildings.map { [$0.name, $0.icon] }])
        var boxes = 0, got: [String] = [], at: [Int] = [], good = true, lines = Set<String>()
        for n in 1...400 {
            let far = g.nextPresent?.at
            g.label = g.labels[n % g.labels.count]
            _ = g.finish(worked: 1500)
            good = good && (g.waiting > 0) == (far == n) && g.came == (far == n)
            lines.insert(g.nextLine)
            while g.waiting > 0, let next = g.nextPresent {
                boxes += 1; at.append(n)
                good = good && next.inside.count == ([100, 200, 300].contains(n) || g.queue.count == 1 ? 1 : 2) && next.inside.allSatisfy { !g.has($0) }
                let pick = next.inside[take == 0 ? 0 : take == 1 ? next.inside.count - 1 : boxes % next.inside.count]
                check(g.choose(pick), true, "\(n): takes the \(pick.id)")
                got.append(pick.id)
                good = good && g.has(pick) && g.wearing.contains(pick.id)
            }
            g.got = []
        }
        check(good, true, "a present exactly when it is due (\(take))"); check(at, Gift.presents, "at every count (\(take))"); check(boxes, 45, "45 opened"); check(g.opened, 45, "and counted")
        check(Set(got).count, 45, "nothing twice"); check(Set(Gift.pool + Gift.milestones).isSubset(of: Set(g.have)), true, "everything in the end"); check(g.queue, [], "nothing left"); check(g.nextPresent == nil, true, "and nothing due"); check(g.waiting, 0, "no empty box")
        check(got[18], "gold", "gold at 100"); check(got[28], "disco", "disco at 200"); check(got[38], "galaxy", "galaxy at 300"); check(g.nextLine, "400 sessions together", "then it just counts")
        check(Set(g.have).isSuperset(of: Gift.work), true, "and everything from work"); check(g.have.count, 45 + 20, "and no more than that")
        // Nothing that is still to come is ever named.
        check(lines.contains { l in all.contains { l.contains($0.title) } }, false, "the line keeps the secret"); check(lines.contains("One more session to the next present"), true, "one more"); check(lines.contains("3 more sessions to the next present"), true, "three more"); check(lines.contains("A present is waiting"), true, "waiting")
        forget("reward\(take)")
    }

    // The queue: the first two, the other one goes to the back.
    let kinds: [[String]] = Game.buildings.map { [$0.name, $0.icon] }
    let g = fresh("reward", ["game.labels": kinds]); func work(_ n: Int) { for i in 0..<n { _ = i; g.label = g.labels[g.sessions.count % 22]; _ = g.finish(worked: 1500) } }
    check(g.nextPresent?.inside.map(\.id), ["flower", "party"], "the first two"); check(g.waiting, 0, "nothing yet"); check(g.choose(Gift.of("flower")!), false, "not before it is there"); check(g.have, [], "so nothing is his"); check(g.nextLine, "One more session to the next present", "the first is close")
    work(1); check(g.waiting, 1, "after one session"); check(g.wearing, [], "nothing on before it is opened"); check(g.choose(Gift.of("bow")!), false, "only what is inside"); check(g.choose(Gift.of("party")!), true, "the second one"); check(g.wearing, ["party"], "and Pip puts it on")
    check(g.queue.first?.id, "glasses", "then the next pair"); check(g.queue.last?.id, "flower", "the other comes round again"); check(g.queue.count, 41, "one less"); check(g.waiting, 0, "one box, one thing"); check(g.choose(Gift.of("glasses")!), false, "not a second one")
    let saved = Game(defaults: g.store); check(saved.have, g.have, "remembered"); check(saved.queue, g.queue, "in order"); check(saved.opened, 1, "and counted")
    // Boxes wait, as many as there are.
    work(5); check(g.waiting, 3, "2, 4 and 6 wait together"); check(g.nextLine, "3 presents are waiting", "said quietly"); check(g.nextPresent?.at, 2, "the oldest first")
    // Taking a session back gives nothing twice and takes nothing.
    let s = g.sessions.last!; g.remove(s); check(g.waiting, 3, "still there"); check(g.best, 6, "it did happen"); g.putBack(s); check(g.waiting, 3, "and not one more")
    for _ in 0..<3 { g.choose(g.nextPresent!.inside[0]) }; check(g.waiting, 0, "all open"); check(g.nextLine, "3 more sessions to the next present", "and on it goes")
    for _ in 0..<4 { g.remove(g.sessions.last!) }; check(g.have.count, 4, "all his still"); check(g.waiting, 0, "nothing new for less"); check(g.nextLine, "7 more sessions to the next present", "as far as it really is")
    work(4); check(g.waiting, 0, "the same count brings nothing again"); check(g.came, false, "and says so"); work(3); check(g.waiting, 1, "nine does"); check(g.came, true, "and says so")
    // Something new in a later version, and something that is gone.
    let more = fresh("reward2", ["pip.have": ["flower"], "pip.opened": 1, "pip.queue": ["cape", "nosuchthing", "flower", "bow"], "game.best": 1])
    check(more.queue.count, 41, "all the rest"); check(more.queue.prefix(3).map(\.id), ["cape", "bow", "party"], "saved ones first, then what it did not know"); forget("reward2")
    check([42, 43, 50].map(Gift.arrival), [370, 380, 450], "with more to give they go on every ten")

    // From 9.0: what was earned then, and no box for it.
    let old = [("flower", 1), ("bow", 3), ("glasses", 6), ("party", 10), ("scarf", 15), ("straw", 22), ("medal", 30), ("grad", 40), ("tophat", 52), ("crown", 70), ("gold", 100)]
    for best in [0, 1, 2, 3, 6, 9, 10, 14, 15, 22, 30, 39, 40, 52, 70, 99, 100, 101, 150, 250, 400] {
        let m = fresh("reward3", ["game.best": best, "game.sessions": past(min(best, 40)), "pip.wearing": ["straw", "gold"], "pip.kept": ["santa", "witch"]]), had = old.filter { $0.1 <= best }.map(\.0)
        check(m.have.map(\.id), had + ["santa", "witch"], "\(best): all of it is his"); check(m.opened, had.count, "\(best): and counts as opened")
        check(m.wearing.contains("straw"), best >= 22, "\(best): still on"); check(m.queue.contains { had.contains($0.id) }, false, "\(best): not offered again")
        // What is due is what 45 presents would have given him by now, less what he has.
        let due = Gift.presents.filter { $0 <= best }.count, boxes = m.waiting
        check(boxes, due - had.count, "\(best): the rest wait"); var n = 0
        while m.waiting > 0, let i = m.nextPresent?.inside { m.choose(i[0]); n += 1 }
        check(n, boxes, "\(best): every one opens"); check(Set(m.have).count, m.have.count, "\(best): nothing twice"); check((m.nextPresent?.at ?? 999) > best, true, "\(best): then the next is ahead")
        _ = Game(defaults: m.store); check(m.have.count, had.count + 2 + n, "\(best): and only once")
    }
    let new = fresh("reward3"); for _ in 0..<3 { _ = new.finish(worked: 1500) }; let again = Game(defaults: new.store); check(again.have, [], "a new town is not taken for an old one"); check(again.waiting, 2, "and its presents wait"); forget("reward3")

    // From work: five sessions of a building, also ones from before.
    let w = fresh("reward4", ["game.sessions": past(4, icon: "gym"), "game.labels": [["Gym", "gym"]]])
    w.label = w.labels[0]; check(w.built("gym"), 4, "four in the town"); _ = w.finish(worked: 1500)
    check(w.got.map(\.id), ["sweatband"], "the fifth brings it"); check(w.wearing, ["sweatband"], "and on it goes"); check(w.why(w.got), "Five sessions at the gym", "with a reason"); check(Today.arrival(w.got), "Pip got a sweatband!", "said once")
    w.remove(w.sessions.last!); w.remove(w.sessions.last!); check(w.has(Gift.of("sweatband")!), true, "kept"); _ = w.finish(worked: 1500); _ = w.finish(worked: 1500); check(w.got, [], "never twice")
    let o = fresh("reward4", ["game.sessions": past(9, icon: "gym") + past(12, icon: "tower") + past(5, icon: "school"), "game.best": 26, "game.labels": [["Reading", "library"]]]); o.label = o.labels[0]; _ = o.finish(worked: 1500)
    check(o.got.map(\.id), ["tie"], "a town from before gets what it is owed"); check(o.why(o.got), "12 sessions at the tower", "the most work first"); _ = o.finish(worked: 1500); check(o.got.map(\.id), ["sweatband"], "one at a time"); _ = o.finish(worked: 1500); check(o.got.map(\.id), ["pencil"], "until it has all"); _ = o.finish(worked: 1500); check(o.got, [], "and no more"); forget("reward4")
    check(o.why([Gift.of("tie")!, Gift.of("sweatband")!]), "From the tower and the gym, to keep", "two places named"); check(Today.arrival([Gift.of("tie")!, Gift.of("pencil")!]), "Pip got a tie and a pencil!", "two things"); check(Today.arrival([.santa, .witch, .bunny]), "Pip got three new things!", "three")
    check(Game.buildings.filter { b in !Gift.work.contains { $0.from == .work(b.icon) } }.map(\.icon).sorted().count, Game.buildings.count - 20, "20 buildings bring something")

    // From the world and the holiday.
    let y = fresh("reward5", ["holiday": 0]); y.now = { day(2026, 6, 10) }; y.turnSeason()
    check(y.place, .beach, "June is the beach"); check(y.wearing, ["shades"], "sunglasses by themselves"); check(y.have, [], "not his yet"); check(y.things.map(\.id), ["shades"], "but there to try")
    _ = y.finish(worked: 1500); check(y.got.map(\.id), ["shades"], "his after one session"); check(y.why(y.got), "From Beach Days, to keep", "with a reason"); y.got = []; _ = y.finish(worked: 1500); check(y.got, [], "once")
    y.now = { day(2026, 7, 10) }; y.turnSeason(); check(y.wearing, ["ranger"], "July brings its own, and June's is put away"); check(y.things.map(\.id), ["shades", "ranger"], "but stays his")
    y.wear(Gift.of("ranger")!, false); check(y.wearing, [], "off is off"); y.turnSeason(); check(y.wearing, [], "until the world turns"); y.now = { day(2026, 8, 3) }; y.turnSeason(); check(y.wearing, ["helmet"], "and then there is a new one")
    while y.waiting > 0 { y.choose(y.nextPresent!.inside[0]) }; check(y.wearing.contains("helmet"), false, "a hat you chose stays on"); check(y.wearing.contains("flower"), true, "the flower"); y.now = { day(2026, 9, 3) }; y.turnSeason(); check(y.wearing.contains("apple"), false, "a world never undresses him"); check(y.wearing.contains("flower"), true, "of what you chose")
    y.now = { day(2026, 10, 30) }; y.turnSeason(); check(y.wearing.contains("witch"), true, "a holiday goes over it"); check(y.place, .mushroom, "in the mushroom wood"); check(y.wearing.contains("flower"), false, "for a few days"); _ = y.finish(worked: 1500); check(Set(y.got.map(\.id)), ["witch", "shroom"], "both are his"); y.got = []
    y.now = { day(2026, 11, 8) }; y.turnSeason(); check(y.wearing.contains("flower"), true, "and it comes back"); check(y.wearing.contains("witch"), false, "the witch hat put away")
    y.now = { day(2026, 12, 20) }; y.turnSeason(); check(y.wearing.contains("santa"), true, "Christmas"); check(y.things.filter { $0 == .santa }.count, 1, "one Santa hat, from the world and the holiday"); y.wear(.santa, false); check(y.wearing.contains("flower"), true, "off again"); y.turnSeason(); check(y.wearing.contains("santa"), false, "and left alone")
    y.now = { day(2027, 1, 9) }; y.turnSeason(); y.now = { day(2027, 12, 20) }; y.turnSeason(); check(y.wearing.contains("santa"), true, "until next year"); forget("reward5")
    let c = fresh("reward5", ["holiday": 1]); c.now = { day(2026, 6, 10) }; c.turnSeason(); check(c.place, .christmas, "always Christmas"); check(c.wearing, ["santa"], "with its hat"); _ = c.finish(worked: 1500); check(c.got, [.santa], "to keep"); forget("reward5")
    let up = fresh("reward5", ["holiday": 0, "holiday.now": "christmas", "pip.noSanta": true, "game.best": 30]); up.now = { day(2026, 12, 24) }; up.turnSeason(); check(up.wearing.contains("santa"), false, "9.0 without the hat stays without it"); forget("reward5")

    // Balls and colors take each other's place.
    let b = fresh("reward6", ["pip.have": ["tennis", "cape", "duck", "helmet", "glasses", "scarf"], "pip.opened": 6, "game.best": 6])
    b.tone = .mint; check(b.wearing, ["tone-mint"], "mint"); b.wear(Gift.of("tennis")!, true); check(b.wearing, ["tennis"], "a tennis ball has no color"); b.wear(Gift.of("tennis")!, false); check(b.wearing, ["tone-mint"], "mint again"); b.wear(Gift.of("tennis")!, true); b.tone = .rose; check(b.wearing, ["tone-rose"], "a color takes its place"); b.tone = .coral; check(b.wearing, [], "coral is just Pip")
    for id in ["cape", "duck", "glasses"] { b.wear(Gift.of(id)!, true) }; check(Set(b.wearing), ["cape", "duck", "glasses"], "one for every spot"); check(b.trying(Gift.of("tennis")!).last, "tennis", "how he would look"); check(b.wearing.contains("tennis"), false, "without putting it on")
    // Nothing piles up by itself: three things at most, one for each spot, and what you chose stays.
    let p = fresh("reward8", ["game.sessions": past(400), "game.best": 400]); var piled = false, twice = false
    while p.waiting > 0 { let g = p.nextPresent!.inside.last!, seen = Set(p.trying(g)); p.choose(g); let on = p.wearing.compactMap(Gift.of); piled = piled || on.count > 3; twice = twice || Set(on.map(\.spot)).count != on.count; check(Set(p.wearing), seen, "looks as it was shown, with the \(g.id)"); check(on.contains(g), true, "and the \(g.id) is on") }
    p.wear(.gold, true); check(p.showing(Gift.of("cape")!), ["gold", "cape"], "to choose from: he and the one thing"); check(p.showing(Gift.of("tennis")!), ["tennis"], "or he as a ball"); p.wear(.gold, false); p.tone = .mint; check(p.wearing.contains { Gift.of($0)?.spot == .skin } || p.showing(Gift.of("cape")!) == ["tone-mint", "cape"], true, "in his own color"); p.tone = .coral
    check(piled, false, "never more than three"); check(twice, false, "never two on one spot")
    for id in ["wizard", "stars", "bandana", "cape", "robot"] { p.wear(Gift.of(id)!, true) }; check(Gift.pool.filter { p.wearing.contains($0.id) }.count >= 5, true, "five if you like"); p.putOn(Gift.of("beanie")!); check(Set(p.wearing).isSuperset(of: ["stars", "bandana", "cape", "robot", "beanie"]), true, "and those stay when something new comes: \(p.wearing)"); check(p.wearing.contains("wizard"), false, "but for the same spot")
    check(Gift.of("helmet")!.clashes(Gift.of("glasses")!), true, "no glasses in a helmet"); check(Gift.of("tie")!.clashes(Gift.of("medal")!), true, "a tie or a medal"); check(Gift.of("tie")!.clashes(Gift.of("tophat")!), false, "a tie and a top hat"); forget("reward8")
    // Pip's pick.
    let own = Set(b.wearing); b.now = { day(2026, 5, 4) }; b.picks = true; var seen = Set<[String]>(), last: Set<String> = [], fits = true
    for i in 0..<40 { b.now = { day(2026, 5, 4 + i) }; b.turnSeason(); let on = b.wearing; b.turnSeason(); fits = fits && b.wearing == on && !on.isEmpty && on.count <= 3 + 1 && Set(on) != last && !(on.contains("helmet") && on.contains("glasses")); last = Set(on); seen.insert(on) }
    check(fits, true, "something else every morning, and the same all day"); check(seen.count > 6, true, "in many ways"); b.picks = false; check(Set(b.wearing), own, "off: as it was before")
    b.picks = true; b.wear(Gift.of("scarf")!, true); let mine = b.wearing; b.picks = false; check(b.wearing, mine, "unless you changed something"); forget("reward6")

    // An old copy has to move in again, and a new one is exactly what it was.
    let id = "local.simpletimer.tests.reward7", d = UserDefaults(suiteName: id)!, folder = FileManager.default.temporaryDirectory.appendingPathComponent("rewards-\(UUID().uuidString)"); d.removePersistentDomain(forName: id); d.set(2, forKey: "holiday")
    d.set(past(12), forKey: "game.sessions"); d.set(12, forKey: "game.best"); d.set(["party"], forKey: "pip.wearing"); d.set(["santa"], forKey: "pip.kept")
    let copies = Backups(defaults: d, folder: folder); check(copies.keep("2026-03-01"), true, "a copy from 9.0")
    let r = Game(defaults: d); check(r.have.map(\.id), ["flower", "bow", "glasses", "party", "santa"], "moved in"); for _ in 0..<4 { _ = r.finish(worked: 1500) }; while r.waiting > 0 { r.choose(r.nextPresent!.inside[1]) }; _ = r.nextMove(); let have = r.have, left = r.queue, n = r.opened, moves = d.stringArray(forKey: "pip.moves")
    check(copies.keep("2026-03-02"), true, "one from now"); for _ in 0..<9 { _ = r.finish(worked: 1500) }; while r.waiting > 0 { r.choose(r.nextPresent!.inside[0]) }
    check(copies.restore(copies.all.first { $0.day == "2026-03-01" }!), true, "back to 9.0"); r.load(); check(r.have.map(\.id), ["flower", "bow", "glasses", "party", "santa"], "moved in again"); check(r.opened, 4, "with four opened"); check(r.waiting, 2, "and what waited then"); check(r.queue.count, 38, "the whole queue"); check(r.wearing, ["party"], "in the same hat")
    check(copies.restore(copies.all.first { $0.day == "2026-03-02" }!), true, "forward again"); r.load(); check(r.have, have, "just what he had"); check(r.queue, left, "in the same order"); check(r.opened, n, "and as many"); check(d.stringArray(forKey: "pip.moves"), moves, "and the moves")
    try? FileManager.default.removeItem(at: folder); forget("reward7"); forget("reward")
}

/// The sixteen ways to finish, and balls that move like what they are.
func motions() {
    let g = fresh("moves"); var bag: [Move] = [], good = true
    for _ in 0..<20 { let round = (0..<16).map { _ in g.nextMove() }; good = good && Set(round).count == 16 && round.first != bag.last; bag = round }
    check(Move.allCases.count, 16, "sixteen ways"); check(good, true, "all of them before one repeats, and never the same twice in a row")
    // Which one is shown: small for a session, the whole turn for a day or a goal.
    g.size = .light; _ = g.finish(worked: 1500); if case .small = g.finishing {} else { check(false, true, "a small one for a session") }
    while g.today.count < g.size.rawValue - 1 { _ = g.finish(worked: 1500) }; _ = g.finish(worked: 1500); check(g.finishing, .lap, "once round for the whole day"); _ = g.finish(worked: 1500); check(g.finishing != .lap, true, "not for one more"); _ = g.finish(worked: 1500, done: true); check(g.finishing, .lap, "once round for something finished"); forget("moves")

    let kinds = [[]] + Gift.everything.filter { $0.spot == .skin }.map { [$0.id] }
    for on in kinds { for hat in [false, true] { for m in Move.allCases {
        let n = Nature.of(on), a = m.motion(n, hat: hat), all = (0...200).map { a.at(a.seconds * Double($0) / 200) }, what = "\(m) as \(on.first ?? "Pip")"
        check(a.seconds < 1.3, true, "\(what) is short"); check(all.first, Pose(), "\(what) starts at rest"); check(all.last, Pose(), "and ends there")
        check(all.allSatisfy { abs($0.x) <= 0.19 && $0.up >= 0 && $0.up <= 0.24 && abs($0.hat.y) <= 0.26 }, true, "\(what) stays in its place"); check(all.allSatisfy { abs($0.turn) < 0.7 }, true, "\(what) never goes all the way round")
        check(all.allSatisfy { $0.wide > 0.8 && $0.wide < 1.25 && $0.tall > 0.7 && $0.tall < 1.25 }, true, "\(what) stays a ball")
        // No jumps: nothing moves more than a little from one frame to the next.
        let frames = (0...Int(a.seconds * 60)).map { a.at(Double($0) / 60) } + [Pose()], steps = zip(frames, frames.dropFirst())
        check(steps.allSatisfy { abs($0.x - $1.x) < 0.03 && abs($0.up - $1.up) < 0.05 && abs($0.turn - $1.turn) < 0.12 && abs($0.wide - $1.wide) < 0.06 && abs($0.eyes.x - $1.eyes.x) < 0.03 && abs($0.eyes.y - $1.eyes.y) < 0.03 }, true, "\(what) is smooth")
    } } }
    // A tennis ball hops higher, a marble hardly, a beach ball takes its time, a whole Earth rocks slowly.
    func top(_ id: String?) -> CGFloat { let m = Motion.hop(0.12, Nature.of(id.map { [$0] } ?? [])); return (0...200).map { m.at(m.seconds * Double($0) / 200).up }.max()! }
    check(top("tennis") > top(nil) * 1.25, true, "a tennis ball goes higher"); check(top("marble") < top(nil) * 0.5, true, "a marble hardly"); check(Motion.hop(0.12, Nature.of(["beach"])).seconds > Motion.hop(0.12, Nature()).seconds * 1.3, true, "a beach ball floats"); check(Motion.hop(0.12, Nature()).seconds < 0.55, true, "a hop is over soon")
    for on in kinds { let l = Motion.lap(Nature.of(on)), end = l.at(l.seconds * 0.55).turn; check(end > 5, true, "a lap goes all the way as \(on.first ?? "Pip")"); check(l.seconds <= 1.5, true, "in time") }
    check(PipView.sway(0.4, at: 1.4, Nature()) < 0.02, true, "Pip is upright again")

    // His friend stays on the floor.
    let host = NSView(frame: NSRect(x: 0, y: 0, width: 200, height: 200)), p = PipView(.happy, ["duck", "party"], side: 100) {}; host.addSubview(p)
    let w = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false); w.contentView = host
    check(p.friend.superlayer === p.layer, true, "next to him, not on him"); check(p.friend.contents != nil, true, "and there"); let was = p.friend.position
    p.pickUp(); p.drag(to: CGPoint(x: 60, y: 40)); for _ in 0..<60 { p.step(1 / 60) }
    check(p.ball.transform.m42 > 20, true, "Pip is up"); check(CATransform3DIsIdentity(p.friend.transform), true, "his friend is not"); check(p.friend.position, was, "and has not moved"); p.letGo()
    check(Pip.hat(["party"]), true, "a hat needs room"); check(Pip.hat([]), false, "Pip alone does not")
    check(Pip.layers(.happy, ["cape", "tennis", "scarf", "bow", "duck", "party", "glasses"], .ball), ["ball-tennis-body", "wear-cape-front", "wear-scarf"], "a scarf goes round the ball"); check(Pip.layers(.happy, ["bow"], .pin), ["wear-bow"], "a bow hangs in front"); check(Pip.over(["helmet"]), true, "the helmet goes over his eyes")
    check(Pip.layers(.happy, ["cape", "scarf", "tone-mint"], .ball), ["tone-mint-body", "wear-cape-front", "wear-scarf"], "the collar of the cape lies on him, under the scarf"); check(Pip.layers(.happy, ["cape"], .back), ["wear-cape"], "and the rest is behind"); check(Pip.layers(.happy, ["backpack"], .ball).last, "wear-backpack-front", "the straps too"); check(Gift.of("wings")!.front, [], "wings have none"); check(Gift.of("cape")!.pictures(eyes: true), ["wear-cape", "wear-cape-front"], "a cape by itself is whole")
    check(Pip.layers(.happy, ["gold", "tone-mint"], .ball), ["gold-body"], "gold covers a color")
}

import Foundation

/// What Pip has, the presents on their way, and what he has on. What there is to have is in Gifts.swift.
/// It all goes by the most sessions there have ever been, so removing one takes nothing back and gives nothing twice.
extension Game {
    private func ids(_ key: String) -> [String] { store.stringArray(forKey: key) ?? [] }

    // MARK: His

    /// Everything Pip has for good, in the order it came.
    private(set) var have: [Gift] {
        get { ids("pip.have").compactMap(Gift.of) }
        set { store.set(newValue.map(\.id), forKey: "pip.have") }
    }
    /// His for good, or here with the season for him to try on.
    func has(_ g: Gift) -> Bool { visiting.contains(g) || have.contains(g) }
    /// Everything in his wardrobe today.
    var things: [Gift] { let own = have; return own + visiting.filter { !own.contains($0) } }

    /// Version 9.0 gave one thing at each of these counts, without a box.
    private static let before10 = [("flower", 1), ("bow", 3), ("glasses", 6), ("party", 10), ("scarf", 15), ("straw", 22), ("medal", 30), ("grad", 40), ("tophat", 52), ("crown", 70), ("gold", 100)]
    /// Called whenever what is saved was read. Settings from before 10.0, an old backup too, know nothing of presents:
    /// what was earned then is his, and counts as that many presents opened.
    /// Only 9.0 writes `pip.kept`. Whoever went back to it for a while brings along what it kept meanwhile.
    func moveIn() {
        guard store.object(forKey: "pip.have") == nil else {
            let own = have, more = ids("pip.kept").compactMap(Gift.of).filter { !own.contains($0) }
            if !more.isEmpty { have = own + more }
            return
        }
        let had = Self.before10.filter { $0.1 <= best }.compactMap { Gift.of($0.0) }
        have = had + ids("pip.kept").compactMap(Gift.of).filter { !had.contains($0) }
        opened = had.count
        store.removeObject(forKey: "pip.queue")
    }

    // MARK: Presents

    /// What is still to come in presents, in order. Things a later version adds join at the end by themselves.
    private(set) var queue: [Gift] {
        get {
            let saved = ids("pip.queue"), known = Set(saved)
            var seen = Set(have.map(\.id))
            return (saved.compactMap(Gift.of) + Gift.pool.filter { !known.contains($0.id) }).filter { $0.from == .present && seen.insert($0.id).inserted }
        }
        set { store.set(newValue.map(\.id), forKey: "pip.queue") }
    }
    /// How many presents have been opened.
    private(set) var opened: Int {
        get { store.integer(forKey: "pip.opened") }
        set { store.set(newValue, forKey: "pip.opened") }
    }
    /// The next box: the count it comes at, and what is inside. Nil when there is nothing left to give.
    /// What is inside is nobody's business until it is opened.
    var nextPresent: (at: Int, inside: [Gift])? {
        let own = have, coming = queue
        let plain = coming.isEmpty ? nil : Gift.arrival(opened - Gift.milestones.filter(own.contains).count)
        if let big = Gift.milestones.first(where: { !own.contains($0) }), case .milestone(let n) = big.from, n < plain ?? .max { return (n, [big]) }
        return plain.map { ($0, Array(coming.prefix(2))) }
    }
    /// How many boxes are waiting to be opened.
    var waiting: Int {
        let own = have, had = Gift.milestones.filter(own.contains), most = best, left = queue.count
        let big = Gift.milestones.filter { g in if case .milestone(let n) = g.from { n <= most && !had.contains(g) } else { false } }.count
        var n = 0
        while n < left, Gift.arrival(opened - had.count + n) <= most { n += 1 }
        return n + big
    }
    /// Whether one of them came with today's work.
    var presentToday: Bool {
        let n = sessions.count, before = n - today.count
        return n > before && (Gift.presents.contains { $0 > before && $0 <= n } || (0...).lazy.map(Gift.arrival).prefix { $0 <= n }.contains { $0 > before })
    }
    /// Takes one thing out of the box and puts it on. The other one goes to the back of the line.
    @discardableResult
    func choose(_ g: Gift) -> Bool {
        guard waiting > 0, let inside = nextPresent?.inside, inside.contains(g) else { return false }
        let line = queue.filter { !inside.contains($0) } + inside.filter { $0 != g && $0.from == .present }
        have += [g]
        queue = line
        opened += 1
        came = false
        putOn(g)
        return true
    }
    /// How far the next present is, and never what it is.
    var nextLine: String {
        guard let next = nextPresent else { return "\(sessions.count) sessions together" }
        let n = waiting
        guard n == 0 else { return n == 1 ? "A present is waiting" : "\(n) presents are waiting" }
        let more = max(1, next.at - sessions.count)
        return (more == 1 ? "One more session" : "\(more) more sessions") + " to the next present"
    }

    // MARK: From the work, the world and the holidays

    /// The world on the island, unless seasons are off.
    var place: World? { world }
    /// What the season has brought along. It is his after one finished session.
    private var visiting: [Gift] {
        let party = holiday?.outfit, world = place?.outfit
        return [party, world == party ? nil : world].compactMap { $0 }
    }
    /// How many sessions put up this building. Every one in the town counts, also those from before 10.0.
    func built(_ icon: String) -> Int { sessions.reduce(0) { $0 + ($1.icon == icon ? 1 : 0) } }

    /// What the session that just finished brings besides its building: something from the season, and something from work
    /// when it was the fifth of its kind. Whatever an older town is still owed comes one at a time, so each has its moment.
    func receive() -> [Gift] {
        let own = have, owed = Gift.work.compactMap { g -> (gift: Gift, icon: String, n: Int)? in
            guard case .work(let b) = g.from, !own.contains(g) else { return nil }
            let n = built(b)
            return n >= Gift.atWork ? (g, b, n) : nil
        }
        var new = visiting.filter { !own.contains($0) } + owed.filter { $0.icon == sessions.last?.icon }.map(\.gift)
        if new.isEmpty, let most = owed.max(by: { $0.n < $1.n }) { new = [most.gift] }
        guard !new.isEmpty else { return [] }
        have = own + new
        for g in new { if case .work = g.from { putOn(g) } }
        return new
    }
    /// Where it came from. Said once, when it arrives.
    func why(_ new: [Gift]) -> String {
        func place(_ b: String) -> String { b == "home" ? "home" : "the " + (Self.buildings.first { $0.icon == b }?.name ?? "town").lowercased() }
        if new.count == 1, case .work(let b)? = new.first?.from { let n = built(b); return (n == 5 ? "Five sessions" : n == 1 ? "One session" : "\(n) sessions") + " at " + place(b) }
        let from = new.compactMap { g -> String? in
            switch g.from {
            case .work(let b): place(b)
            case .world(let w): w.title
            case .holiday(let h): h == .valentine ? "Valentine's Day" : h.rawValue.capitalized
            case .present, .milestone: nil
            }
        }
        return from.isEmpty ? "" : "From " + Self.list(from) + ", to keep"
    }
    static func list(_ all: [String]) -> String { all.count < 2 ? all.first ?? "" : all.dropLast().joined(separator: ", ") + " and " + all.last! }

    // MARK: What he has on

    /// Everything put on him by hand, also what belongs to a season that is not here now. It comes back with it.
    private var chosen: [Gift] {
        get { ids("pip.wearing").compactMap(Gift.of) }
        set { store.set(newValue.map(\.id), forKey: "pip.wearing") }
    }
    /// Ids of everything on him, for `Pip.picture`. His color is one of them, when it can be seen.
    var wearing: [String] {
        let season = seasonal, on = chosen.filter { g in has(g) && !season.contains { $0.spot == g.spot } } + season
        return on.map(\.id) + (on.contains { $0.spot == .skin } ? [] : tone.mark)
    }
    /// What the time of year puts on him by itself. A holiday's goes over what is on that spot, without taking it away.
    /// A world stays for a month, so what comes with it goes on only where he has nothing.
    private var seasonal: [Gift] {
        let party = holiday?.outfit, on = store.bool(forKey: "pip.noSanta") ? [] : [party].compactMap { $0 }
        guard let w = place, w.outfit != party, store.string(forKey: "pip.noWorld") != w.rawValue else { return on }
        let his = on + chosen.filter(has)
        return his.count >= Self.most || his.contains(where: w.outfit.clashes) ? on : on + [w.outfit]
    }
    /// A new season starts with its own outfit on. Whoever took one off is left alone until the next.
    func turnSeason() {
        let now = holiday?.rawValue ?? ""
        if store.string(forKey: "holiday.now") ?? "" != now {
            store.set(now, forKey: "holiday.now")
            store.removeObject(forKey: "pip.noSanta")
        }
        if let no = store.string(forKey: "pip.noWorld"), no != place?.rawValue { store.removeObject(forKey: "pip.noWorld") }
        dressHimself()
    }
    var tone: Pip.Tone {
        get { Pip.Tone(rawValue: store.string(forKey: "pip.tone") ?? "") ?? .coral }
        set { // a color is a ball too, so it takes the place of any other
            store.set(newValue.rawValue, forKey: "pip.tone")
            chosen = chosen.filter { $0.spot != .skin }
            store.removeObject(forKey: "pip.own")
        }
    }
    /// As many as he puts on by himself, his ball counted. More than that is up to you.
    static let most = 3
    /// What went on by itself the moment it came, and has not been touched since.
    private var auto: [String] {
        get { ids("pip.auto") }
        set { store.set(newValue, forKey: "pip.auto") }
    }
    /// Something new goes on at once. So that it never piles up, what went on the same way before makes room: whatever is
    /// in the way first, then the oldest, and his ball last. What you put on yourself stays.
    func putOn(_ g: Gift) {
        let was = auto
        wear(g, true)
        auto = was.filter { $0 != g.id } + [g.id]
        while true {
            let on = wearing.compactMap(Gift.of), spare = chosen.filter { $0 != g && auto.contains($0.id) }
            guard let out = spare.first(where: g.clashes) ?? (on.count > Self.most ? spare.first { $0.spot != .skin } ?? spare.first : nil) else { return }
            chosen = chosen.filter { $0 != out }
            auto = auto.filter { $0 != out.id }
        }
    }
    /// One thing in each spot.
    func wear(_ g: Gift, _ on: Bool) {
        guard has(g) else { return }
        auto = auto.filter { $0 != g.id }
        store.removeObject(forKey: "pip.own")
        let party = holiday?.outfit
        // What you chose stays on, and what you took off stays off, until the season turns.
        if let w = place, g.spot == w.outfit.spot, !(on && g == w.outfit) { store.set(w.rawValue, forKey: "pip.noWorld") }
        if g == party { store.set(!on, forKey: "pip.noSanta"); if on { return } }
        if on, g.spot == party?.spot { store.set(true, forKey: "pip.noSanta") }
        chosen = chosen.filter { $0 != g && !(on && $0.spot == g.spot) } + (on ? [g] : [])
    }
    /// He himself with nothing but this, for choosing between two: neither is half hidden by what he has on already.
    func showing(_ g: Gift) -> [String] { g.spot == .skin ? [g.id] : wearing.filter { Gift.of($0)?.spot == .skin || Pip.Tone(mark: $0) != nil } + [g.id] }
    /// How he would look with this just put on, for a picture. The rest makes room the same way.
    func trying(_ g: Gift) -> [String] {
        var on = wearing.compactMap(Gift.of).filter { !$0.clashes(g) }
        while on.count >= Self.most, let i = on.firstIndex(where: { auto.contains($0.id) && $0.spot != .skin }) ?? on.firstIndex(where: { auto.contains($0.id) }) { on.remove(at: i) }
        on.append(g)
        return on.map(\.id) + (on.contains { $0.spot == .skin } ? [] : tone.mark)
    }

    // MARK: Pip's pick

    /// He dresses himself every morning from what he has.
    var picks: Bool {
        get { store.bool(forKey: "pip.pick") }
        set {
            guard newValue != picks else { return }
            store.set(newValue, forKey: "pip.pick")
            store.removeObject(forKey: "pip.picked")
            if newValue {
                let own = ids("pip.wearing")
                dressHimself()
                store.set(own, forKey: "pip.own")
            } else if let own = store.stringArray(forKey: "pip.own") { // as it was, unless you changed something since
                store.set(own, forKey: "pip.wearing")
                store.removeObject(forKey: "pip.own")
            }
        }
    }
    private func dressHimself() {
        let d = day(now())
        guard picks, store.string(forKey: "pip.picked") != d else { return }
        store.set(d, forKey: "pip.picked")
        let own = have, was = Set(chosen.map(\.id)), seed = d.utf8.reduce(UInt64(5381)) { $0 &* 33 &+ UInt64($1) }
        for turn in 0..<8 { // something else than yesterday, if there is anything else
            chosen = Self.pick(from: own, seed: seed &+ UInt64(turn) &* 7919)
            if Set(chosen.map(\.id)) != was { break }
        }
    }
    /// Two or three things that go together, and always the same ones for the same day.
    static func pick(from own: [Gift], seed: UInt64) -> [Gift] {
        var s = seed
        func roll(_ n: Int) -> Int {
            s = s &+ 0x9E37_79B9_7F4A_7C15
            var z = s
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9; z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB; z ^= z >> 31
            return Int(z >> 33) % max(1, n)
        }
        func one(_ spots: [Gift.Spot], _ chance: Int) -> Gift? {
            let all = own.filter { spots.contains($0.spot) }, yes = roll(100) < chance, i = roll(all.count)
            return yes && !all.isEmpty ? all[i] : nil
        }
        var on: [Gift] = []
        for g in [one([.head], 75), one([.face, .neck], 55), one([.back, .side], 50), one([.skin], 35)] { if let g, on.count < most, !on.contains(where: g.clashes) { on.append(g) } }
        if on.isEmpty, !own.isEmpty { on = [own[roll(own.count)]] }
        return on
    }

    // MARK: Finishing

    /// The next small way to finish. All sixteen come round before one is seen again.
    func nextMove() -> Move {
        var left = ids("pip.moves").compactMap(Move.init)
        if left.isEmpty { left = Move.allCases }
        let m = left.removeFirst()
        if left.isEmpty { left = Move.allCases.shuffled(); if left[0] == m { left.swapAt(0, 1) } }
        store.set(left.map(\.rawValue), forKey: "pip.moves")
        return m
    }
}

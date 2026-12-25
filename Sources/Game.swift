import Foundation

/// How much you want to do today, in finished sessions.
enum DaySize: Int, CaseIterable {
    case light = 2, medium = 4, heavy = 6
    var title: String { switch self { case .light: "Light"; case .medium: "Medium"; case .heavy: "Heavy" } }
    var icon: String { switch self { case .light: "light"; case .medium: "medium"; case .heavy: "heavy" } }
    /// What joins the street once the goal is met.
    /// Starting from its own one and taking turns, so a week of good days is not a row of Ferris wheels.
    func prize(after days: Int) -> String {
        let all = ["balloon", "wheel", "castle"]
        return all[(DaySize.allCases.firstIndex(of: self)! + days) % all.count]
    }
}

/// What a session is for. Each one puts up its own kind of building.
struct Label: Equatable { var name: String; var icon: String }

/// `flag` is for one that finished what it set out to.
struct Session: Equatable { var at: Date; var seconds: Double; var label: String; var icon: String; var flag = false }

/// Every finished session builds a home that stays in your town, and brings Pip closer to a gift.
final class Game {
    /// A break nobody gave a length.
    static let rest: Double = 300
    /// Finishing what you set out to counts sooner than just putting in the time.
    static let shortest: Double = 600, shortestDone: Double = 180
    static let usual = [Label(name: "Work", icon: "tower"), Label(name: "School", icon: "school"), Label(name: "Personal", icon: "home")]
    private static let spare = ["bank", "hall", "lighthouse", "shop", "cabin", "tower"]

    private let defaults: UserDefaults
    var store: UserDefaults { defaults }
    private let calendar: Calendar
    var now: () -> Date = Date.init
    private(set) var sessions: [Session]
    private(set) var labels: [Label]
    private var goals: [String: Int]
    /// A break runs like any timer but builds nothing. It lasts for one timer.
    var onBreak: Bool { didSet { defaults.set(onBreak, forKey: "game.break") } }

    init(defaults: UserDefaults, calendar: Calendar = .current) {
        self.defaults = defaults
        self.calendar = calendar
        sessions = []; labels = []; goals = [:]
        onBreak = defaults.bool(forKey: "game.break")
        load()
    }
    /// From what is saved. Also after going back to a backup.
    func load() {
        sessions = (defaults.array(forKey: "game.sessions") as? [[String: Any]] ?? []).compactMap {
            guard let at = $0["at"] as? Double, let s = $0["s"] as? Double else { return nil }
            return Session(at: Date(timeIntervalSince1970: at), seconds: s, label: $0["label"] as? String ?? "", icon: Self.named($0["icon"] as? String ?? ""), flag: $0["flag"] as? Bool ?? false)
        }
        let saved = (defaults.array(forKey: "game.labels") as? [[String]] ?? []).filter { $0.count == 2 }.map { Label(name: $0[0], icon: Self.named($0[1])) }
        labels = saved.isEmpty ? Self.usual : saved
        goals = defaults.dictionary(forKey: "game.goals") as? [String: Int] ?? [:]
    }

    /// Version 3.0 saved emoji. Anything unknown becomes a house.
    private static func named(_ icon: String) -> String {
        let old = ["🏦": "bank", "🏫": "school", "🏢": "tower", "🏛️": "hall", "🏨": "lighthouse", "🏪": "shop"]
        return old[icon] ?? ((spare + ["school"]).contains(icon) ? icon : "home")
    }

    // MARK: Days

    /// Days turn over at 4 in the morning, so a late night still counts for today.
    func day(_ date: Date) -> String {
        // Asked for every session at once, so each quarter of an hour is worked out only one time.
        let quarter = Int((date.timeIntervalSince1970 / 900).rounded(.down))
        if let known = days[quarter] { return known }
        let d = dayOf(date)
        days[quarter] = d
        return d
    }
    private var days: [Int: String] = [:]
    private func dayOf(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date.addingTimeInterval(-4 * 3600))
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }
    private func daysAgo(_ n: Int) -> Date { calendar.date(byAdding: .day, value: -n, to: now())! }

    var size: DaySize {
        get { DaySize(rawValue: goals[day(now())] ?? defaults.integer(forKey: "game.size")) ?? .light }
        set {
            goals[day(now())] = newValue.rawValue
            defaults.set(newValue.rawValue, forKey: "game.size")
            defaults.set(goals, forKey: "game.goals")
        }
    }
    func sessions(on date: Date) -> [Session] { let d = day(date); return sessions.filter { day($0.at) == d } }
    var today: [Session] { sessions(on: now()) }
    var goalMet: Bool { today.count >= size.rawValue }

    /// Days with the goal met, going back. Today only ever adds to it, and one day off in seven does not break it.
    var streak: Int {
        var counts: [String: Int] = [:]
        for s in sessions { counts[day(s.at), default: 0] += 1 }
        func met(_ n: Int) -> Bool {
            let d = day(daysAgo(n))
            guard let count = counts[d], let goal = goals[d] else { return false }
            return count >= goal
        }
        var n = met(0) ? 1 : 0, ago = 1, off = -7
        while true {
            if met(ago) { n += 1 } else if met(ago + 1), ago - off >= 7 { off = ago } else { return n }
            ago += 1
        }
    }

    // MARK: Pip

    /// Everything there is to wear: what the season brings, what was kept from earlier ones, and what sessions earn.
    var gifts: [Gift] { let kept = store.stringArray(forKey: "pip.kept") ?? []; return Gift.extras.filter { $0 == holiday?.outfit || kept.contains($0.id) } + Gift.all }
    /// The most sessions there have ever been, so removing one never takes a gift back.
    var best: Int { max(sessions.count, defaults.integer(forKey: "game.best")) }
    var nextGift: Gift? { gifts.first { $0.at > best } }
    func has(_ g: Gift) -> Bool { best >= g.at }
    /// Just unlocked by the last session.
    var newGift: Gift?

    private(set) var wearing: [String] {
        get {
            let have = gifts, on = (defaults.stringArray(forKey: "pip.wearing") ?? []).filter { id in have.contains { $0.id == id } }
            // The outfit of the season goes over what is on that spot, without taking it away.
            guard let o = seasonal else { return on + tone.mark }
            return on.filter { id in id != o.id && !have.contains { $0.id == id && $0.spot == o.spot } } + [o.id] + tone.mark
        }
        set { defaults.set(newValue.filter { !$0.hasPrefix("tone-") }, forKey: "pip.wearing") }
    }
    private var seasonal: Gift? { defaults.bool(forKey: "pip.noSanta") ? nil : holiday?.outfit }
    /// A new season starts with its own outfit on and its own alarm.
    func turnSeason() {
        let now = holiday?.rawValue ?? ""
        guard defaults.string(forKey: "holiday.now") ?? "" != now else { return }
        defaults.set(now, forKey: "holiday.now")
        defaults.removeObject(forKey: "pip.noSanta")
    }
    var tone: Pip.Tone {
        get { Pip.Tone(rawValue: defaults.string(forKey: "pip.tone") ?? "") ?? .coral }
        set { defaults.set(newValue.rawValue, forKey: "pip.tone") }
    }
    /// One thing in each spot.
    func wear(_ g: Gift, _ on: Bool) {
        guard has(g) else { return }
        let o = holiday?.outfit
        if g == o { defaults.set(!on, forKey: "pip.noSanta"); return }
        if g.spot == o?.spot, on { defaults.set(true, forKey: "pip.noSanta") }
        let saved = defaults.stringArray(forKey: "pip.wearing") ?? []
        wearing = saved.filter { id in id != g.id && !(on && (Gift.extras + Gift.all).contains { $0.id == id && $0.spot == g.spot }) } + (on ? [g.id] : [])
    }

    // MARK: The town

    /// Everything ever built, in order, with a landmark for each day that met its goal.
    var town: [(icon: String, flag: Bool, session: Session?)] {
        var all: [(String, Bool, Session?)] = starter.map { [($0, false, nil)] } ?? [], today = "", count = 0, met = 0
        for s in sessions {
            let d = day(s.at)
            if d != today { today = d; count = 0 }
            count += 1
            all.append((s.icon, s.flag, s))
            if let goal = goals[d], count == goal, let size = DaySize(rawValue: goal) { all.append((size.prize(after: met), false, nil)); met += 1 }
        }
        return all
    }
    /// What finishing today puts up.
    var prize: String {
        var counts: [String: Int] = [:]
        for s in sessions { counts[day(s.at), default: 0] += 1 }
        counts[day(now())] = nil
        return size.prize(after: counts.filter { d, n in goals[d].map { n >= $0 && DaySize(rawValue: $0) != nil } ?? false }.count)
    }
    /// The home from the welcome. It is only ever given to a town with nothing in it, so nothing has to move.
    private(set) var starter: String? {
        get { defaults.string(forKey: "town.starter") }
        set { defaults.set(newValue, forKey: "town.starter") }
    }
    func giveStarter() { if starter == nil, sessions.isEmpty { starter = "home" } }
    var townName: String {
        switch sessions.count { case ..<5: "Your camp"; case ..<15: "Your hamlet"; case ..<40: "Your village"; case ..<100: "Your town"; default: "Your city" }
    }

    enum Mark { case none, some, met }
    /// Seven days ending today.
    var week: [(date: Date, mark: Mark)] { week(back: 0) }
    func week(back: Int) -> [(date: Date, mark: Mark)] {
        (back * 7..<back * 7 + 7).reversed().map { n in
            let date = daysAgo(n), count = sessions(on: date).count
            return (date.addingTimeInterval(-4 * 3600), count == 0 ? .none : count >= goals[day(date)] ?? 1 ? .met : .some)
        }
    }

    // MARK: Playing

    var onBuilt: (Session) -> Void = { _ in }
    /// Returns what was built, or nothing for a break or a timer that is too short.
    func finish(worked: Double, label given: Label? = nil, done: Bool = false, at: Date? = nil) -> Session? {
        guard !onBreak, worked >= (done ? Self.shortestDone : Self.shortest) - 1 else { return nil }
        let l = given ?? label, s = Session(at: at ?? now(), seconds: worked.rounded(), label: l.name, icon: l.icon, flag: done)
        if goals[day(s.at)] == nil { goals[day(s.at)] = size.rawValue; defaults.set(goals, forKey: "game.goals") }
        let before = best
        sessions.append(s)
        saveSessions()
        onBuilt(s)
        if sessions.count > before { defaults.set(sessions.count, forKey: "game.best") }
        newGift = gifts.last { $0.at > before && $0.at <= best }
        // One session during a holiday, and its outfit is Pip's for good.
        let kept = defaults.stringArray(forKey: "pip.kept") ?? []
        if let o = holiday?.outfit, !kept.contains(o.id) {
            defaults.set(kept + [o.id], forKey: "pip.kept")
            if newGift == nil { newGift = o; return s }
        }
        if let g = newGift { wear(g, true) }
        return s
    }

    /// What the last session was for got done after all.
    func plantFlag() {
        guard !sessions.isEmpty else { return }
        sessions[sessions.count - 1].flag = true
        saveSessions()
    }

    func remove(_ s: Session) {
        guard let i = sessions.lastIndex(of: s) else { return }
        sessions.remove(at: i)
        saveSessions()
    }
    func putBack(_ s: Session) {
        sessions.insert(s, at: sessions.firstIndex { $0.at > s.at } ?? sessions.count)
        saveSessions()
    }

    private func saveSessions() {
        defaults.set(sessions.map { ["at": $0.at.timeIntervalSince1970, "s": $0.seconds, "label": $0.label, "icon": $0.icon, "flag": $0.flag] as [String: Any] }, forKey: "game.sessions")
    }

    // MARK: Labels

    var label: Label {
        get { let n = defaults.string(forKey: "game.label"); return labels.first { $0.name == n } ?? labels.last { $0.name == "Personal" } ?? labels[0] }
        set { defaults.set(newValue.name, forKey: "game.label") }
    }
    var icon: String { onBreak ? "cup" : label.icon }

    func addLabel(_ text: String) {
        let name = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(18))
        guard !name.isEmpty else { return }
        if let same = labels.first(where: { $0.name.lowercased() == name.lowercased() }) { label = same; return }
        guard labels.count < 8 else { return }
        let new = Label(name: name, icon: Self.spare.first { i in !labels.contains { $0.icon == i } } ?? "home")
        labels.append(new)
        saveLabels()
        label = new
    }
    /// Chosen in the welcome.
    func setLabels(_ new: [Label]) { guard !new.isEmpty else { return }; labels = new; saveLabels(); label = new[0] }
    func removeLabel(_ l: Label) {
        guard labels.count > 1 else { return }
        labels.removeAll { $0 == l }
        saveLabels()
    }
    func putBack(_ l: Label, at i: Int) { labels.insert(l, at: min(i, labels.count)); saveLabels() }
    private func saveLabels() { defaults.set(labels.map { [$0.name, $0.icon] }, forKey: "game.labels") }

    enum Purpose: Equatable { case label(Label), rest }

    /// Finds a label in what was typed: "45 min school", "25 for homework", "10 min break".
    func purpose(in text: String) -> (Purpose, rest: String)? {
        var words = text.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        if words.count > 40 { words = Array(words.prefix(20) + words.suffix(20)) } // as in splitAim
        func plain(_ w: String) -> String { w.trimmingCharacters(in: CharacterSet(charactersIn: "#,.!()")) }
        func means(_ w: String) -> Bool { isTime(w) || isTime("5 " + w) }
        var found: Purpose?
        if words.contains(where: { plain($0) == "break" }) {
            found = .rest
            words.removeAll { plain($0) == "break" }
        } else {
            let also = ["recruiting": ["recruiting", "ib", "banking", "interview", "interviews", "technicals"], "school": ["study", "studying", "homework", "class"], "work": ["job", "office", "meeting"], "projects": ["project"], "creative": ["writing", "design", "music"]]
            search: for l in labels {
                let name = l.name.lowercased().split(separator: " ").map(String.init)
                if let i = words.indices.first(where: { words[$0...].prefix(name.count).map(plain) == name }), !name.allSatisfy(means) {
                    words.removeSubrange(i..<i + name.count); found = .label(l); break
                }
                for w in [name.first ?? ""] + (also[name.last ?? ""] ?? []) where w.count > 1 && !means(w) {
                    if let i = words.firstIndex(where: { plain($0) == w }) { words.remove(at: i); found = .label(l); break search }
                }
            }
        }
        guard let found else { return nil }
        words.removeAll { w in w.allSatisfy(\.isLetter) && !means(w) && !["until", "till", "til", "by", "at", "noon", "midnight", "past", "am", "pm", "more", "add", "plus"].contains(w) }
        if words.allSatisfy({ w in w.allSatisfy(\.isLetter) && !isTime(w) }) { words = [] }
        return (found, words.joined(separator: " "))
    }
}

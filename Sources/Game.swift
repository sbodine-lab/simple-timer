import Foundation

/// How much you want to do today, in finished sessions.
enum DaySize: Int, CaseIterable {
    case light = 2, medium = 4, heavy = 6
    var title: String { switch self { case .light: "Light"; case .medium: "Medium"; case .heavy: "Heavy" } }
    var icon: String { switch self { case .light: "light"; case .medium: "medium"; case .heavy: "heavy" } }
    /// What joins the street once the goal is met, one landmark for each day.
    static let landmarks = ["balloon", "wheel", "castle", "windmill", "fountain", "carousel", "treehouse", "clocktower"]
    private var first: Int { DaySize.allCases.firstIndex(of: self)! }
    /// The one the town has the fewest of, looking from its own one on. So all eight come before one comes again.
    func prize(standing: [String]) -> String {
        let turns = Self.landmarks.indices.map { Self.landmarks[(first + $0) % Self.landmarks.count] }, had = turns.map { l in standing.filter { $0 == l }.count }
        return turns[had.firstIndex(of: had.min()!)!]
    }
    /// How version 9 chose, out of three. Days from before nothing was saved for keep what they have.
    func prize(after days: Int) -> String { Self.landmarks[(first + days) % 3] }
}

/// What a session is for. Each one puts up its own kind of building.
struct Label: Equatable { var name: String; var icon: String }

/// `flag` is for one that finished what it set out to. `turn` is how many of its kind stood before it, which picks its color.
/// Sessions from before version 10 have no turn, and keep the look they had.
/// `day` is the day it counted for where you were then, so a trip to another time zone never takes a finished day apart. Older ones have none.
struct Session: Equatable { var at: Date; var seconds: Double; var label: String; var icon: String; var flag = false; var turn: Int?; var day: String? }

/// Every finished session builds a home that stays in your town, and brings Pip closer to a gift.
final class Game {
    /// A break nobody gave a length.
    static let rest: Double = 300
    /// Finishing what you set out to counts sooner than just putting in the time.
    static let shortest: Double = 600, shortestDone: Double = 180
    static let usual = [Label(name: "Work", icon: "tower"), Label(name: "School", icon: "school"), Label(name: "Personal", icon: "home")]
    private static let spare = ["bank", "hall", "lighthouse", "shop", "cabin", "tower", "library", "lab", "studio", "gym", "castle", "wheel", "balloon", "cafe", "greenhouse", "hospital", "courthouse", "theater", "stadium", "workshop"]
    /// Every building a kind of work can put up, with a word for each, in the order they are offered.
    static let buildings: [(icon: String, name: String)] = [("home", "Home"), ("tower", "Tower"), ("school", "School"), ("bank", "Bank"), ("shop", "Shop"), ("cabin", "Cabin"), ("library", "Library"),
        ("lab", "Observatory"), ("studio", "Studio"), ("gym", "Gym"), ("lighthouse", "Lighthouse"), ("hall", "Hall"), ("castle", "Castle"), ("wheel", "Big wheel"), ("balloon", "Balloon"),
        ("cafe", "Café"), ("greenhouse", "Greenhouse"), ("hospital", "Hospital"), ("courthouse", "Courthouse"), ("theater", "Theater"), ("stadium", "Stadium"), ("workshop", "Workshop")]

    static func building(named icon: String) -> String { buildings.first { $0.icon == icon }?.name ?? "Home" }

    private let defaults: UserDefaults
    var store: UserDefaults { defaults }
    private(set) var calendar: Calendar
    var now: () -> Date = Date.init
    private(set) var sessions: [Session]
    private(set) var labels: [Label]
    private(set) var goals: [String: Int]
    /// The landmark each day has earned, by day.
    private var prizes: [String: String] = [:]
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
        if defaults.object(forKey: "town.since10") == nil { defaults.set(Date().timeIntervalSince1970, forKey: "town.since10") }
        prizes = defaults.dictionary(forKey: "game.prizes") as? [String: String] ?? [:]
        sessions = (defaults.array(forKey: "game.sessions") as? [[String: Any]] ?? []).compactMap {
            guard let at = $0["at"] as? Double, let s = $0["s"] as? Double else { return nil }
            return Session(at: Date(timeIntervalSince1970: at), seconds: s, label: $0["label"] as? String ?? "", icon: Self.named($0["icon"] as? String ?? ""), flag: $0["flag"] as? Bool ?? false, turn: turn(at, $0["turn"] as? Int), day: $0["day"] as? String)
        }
        let saved = (defaults.array(forKey: "game.labels") as? [[String]] ?? []).filter { $0.count == 2 }.map { Label(name: $0[0], icon: Self.named($0[1])) }
        labels = saved.isEmpty ? Self.usual : saved
        goals = defaults.dictionary(forKey: "game.goals") as? [String: Int] ?? [:]
        moveIn()
    }

    /// Nothing for a session from before version 10 first ran, so what it built stays as it is.
    private func turn(_ at: Double, _ turn: Int?) -> Int? { at < defaults.double(forKey: "town.since10") ? nil : turn ?? Int(at) }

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
        let c = calendar.dateComponents([.year, .month, .day], from: Daily.day(date, calendar))
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }
    func day(of s: Session) -> String { s.day ?? day(s.at) }
    /// The Mac is in another time zone now.
    func moved(to c: Calendar = .current) { calendar = c; days = [:] }
    private func daysAgo(_ n: Int) -> Date { calendar.date(byAdding: .day, value: -n, to: now())! }

    var size: DaySize {
        get { DaySize(rawValue: goals[day(now())] ?? defaults.integer(forKey: "game.size")) ?? .light }
        set {
            earning(day(now())) { goals[day(now())] = newValue.rawValue }
            defaults.set(newValue.rawValue, forKey: "game.size")
            defaults.set(goals, forKey: "game.goals")
        }
    }
    func sessions(on date: Date) -> [Session] { let d = day(date); return sessions.filter { day(of: $0) == d } }
    var today: [Session] { sessions(on: now()) }
    var goalMet: Bool { today.count >= size.rawValue }

    /// Days with the goal met, going back. Today only ever adds to it, and one day off in seven does not break it.
    var streak: Int {
        var counts: [String: Int] = [:]
        for s in sessions { counts[day(of: s), default: 0] += 1 }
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

    // What he has and has on is in Presents.swift.

    /// The most sessions there have ever been, so removing one never takes a gift back.
    var best: Int { max(sessions.count, defaults.integer(forKey: "game.best")) }
    /// What the last session brought besides its building, from the work or the season. Shown once.
    var got: [Gift] = []
    /// The last session brought a present.
    var came = false
    /// How Pip shows that the last session is over: once round for a goal or a whole day, and something small for any other.
    private(set) var finishing = Finish.hop

    // MARK: The town

    /// Everything ever built, in order, with a landmark for each day that met its goal.
    var town: [(icon: String, flag: Bool, session: Session?)] { town(of: sessions[...]) }
    /// The town as it was after the first of them.
    func town(of sessions: ArraySlice<Session>) -> [(icon: String, flag: Bool, session: Session?)] {
        var all: [(String, Bool, Session?)] = starter.map { [($0, false, nil)] } ?? [], counts: [String: Int] = [:], met = 0
        for s in sessions {
            let d = day(of: s)
            counts[d, default: 0] += 1
            all.append((s.icon, s.flag, s))
            if let goal = goals[d], counts[d] == goal, let size = DaySize(rawValue: goal) { all.append((prizes[d] ?? size.prize(after: met), false, nil)); met += 1 }
        }
        return all
    }
    private var landmarks: [String] { town.filter { $0.session == nil }.map(\.icon) }
    /// What finishing today puts up, or what it has put up.
    var prize: String { prizes[day(now())] ?? (goalMet ? landmarks.last : nil) ?? size.prize(standing: landmarks) }
    /// The moment a day's goal is met its landmark is picked and written down, and from then on it is that day's.
    private func earning(_ d: String, _ change: () -> Void) {
        func size() -> DaySize? { goals[d].flatMap { g in sessions.filter { day(of: $0) == d }.count >= g ? DaySize(rawValue: g) : nil } }
        let before = size() == nil ? landmarks : nil
        change()
        guard let before, let size = size(), prizes[d] == nil else { return }
        prizes[d] = size.prize(standing: before)
        defaults.set(prizes, forKey: "game.prizes")
    }
    /// The home from the welcome. It is only ever given to a town with nothing in it, so nothing has to move.
    private(set) var starter: String? {
        get { defaults.string(forKey: "town.starter") }
        set { defaults.set(newValue, forKey: "town.starter") }
    }
    func giveStarter() { if starter == nil, sessions.isEmpty { starter = "home" } }
    var townSize: String { Self.townSize(sessions.count) }
    static func townSize(_ built: Int) -> String {
        switch built { case ..<5: "camp"; case ..<15: "hamlet"; case ..<40: "village"; case ..<100: "town"; default: "city" }
    }

    enum Mark { case none, some, met }
    /// Seven days ending today, each by the moment it began.
    var week: [(date: Date, mark: Mark)] { week(back: 0) }
    func week(back: Int) -> [(date: Date, mark: Mark)] {
        (back * 7..<back * 7 + 7).reversed().map { n in
            let date = daysAgo(n), count = sessions(on: date).count
            return (calendar.date(bySettingHour: 4, minute: 0, second: 0, of: Daily.day(date, calendar))!, count == 0 ? .none : count >= goals[day(date)] ?? 1 ? .met : .some)
        }
    }

    // MARK: Playing

    var onBuilt: (Session) -> Void = { _ in }
    /// Returns what was built, or nothing for a break or a timer that is too short.
    func finish(worked: Double, label given: Label? = nil, done: Bool = false, at: Date? = nil) -> Session? {
        guard !onBreak, worked >= (done ? Self.shortestDone : Self.shortest) - 1 else { return nil }
        let l = given ?? label, at = at ?? now(), s = Session(at: at, seconds: worked.rounded(), label: l.name, icon: l.icon, flag: done, turn: turn(at.timeIntervalSince1970, sessions.filter { $0.icon == l.icon }.count), day: day(at)), d = day(at)
        if goals[d] == nil { goals[d] = size.rawValue; defaults.set(goals, forKey: "game.goals") }
        let before = best, boxes = waiting
        earning(d) { sessions.append(s) }
        saveSessions()
        onBuilt(s)
        if sessions.count > before { defaults.set(sessions.count, forKey: "game.best") }
        got = receive()
        came = waiting > boxes
        finishing = done || sessions(on: s.at).count == goals[d] ? .lap : .small(nextMove())
        return s
    }

    /// The same session went on, so what it built is bigger. Nil when there is nothing to add, or it was taken away.
    func grow(_ s: Session, to seconds: Double) -> Session? {
        guard let i = sessions.lastIndex(where: { $0.at == s.at }), seconds.rounded() > sessions[i].seconds else { return nil }
        sessions[i].seconds = seconds.rounded()
        saveSessions()
        return sessions[i]
    }

    /// What a session was for got done after all. Nothing happens when it was taken away again.
    @discardableResult
    func plantFlag(on s: Session) -> Session? {
        guard let i = sessions.lastIndex(where: { $0.at == s.at }) else { return nil }
        sessions[i].flag = true
        saveSessions()
        return sessions[i]
    }

    /// Where it stood, to put it back exactly there.
    @discardableResult
    func remove(_ s: Session) -> Int? {
        guard let i = sessions.lastIndex(of: s) else { return nil }
        defaults.set(best, forKey: "game.best")
        sessions.remove(at: i)
        saveSessions()
        return i
    }
    func putBack(_ s: Session, at i: Int? = nil) {
        guard !sessions.contains(s) else { return }
        sessions.insert(s, at: min(i ?? sessions.firstIndex { $0.at > s.at } ?? sessions.count, sessions.count))
        saveSessions()
    }

    private func saveSessions() {
        defaults.set(sessions.map { s in
            var d: [String: Any] = ["at": s.at.timeIntervalSince1970, "s": s.seconds, "label": s.label, "icon": s.icon, "flag": s.flag]
            d["turn"] = s.turn; d["day"] = s.day
            return d
        }, forKey: "game.sessions")
    }

    // MARK: Labels

    var label: Label {
        get { let n = defaults.string(forKey: "game.label"); return labels.first { $0.name == n } ?? labels.last { $0.name == "Personal" } ?? labels[0] }
        set { defaults.set(newValue.name, forKey: "game.label") }
    }
    var icon: String { onBreak ? "cup" : label.icon }

    /// A different building for a kind of work, from the next session on.
    func setIcon(_ l: Label, _ icon: String) {
        guard let i = labels.firstIndex(of: l) else { return }
        let was = label == l
        labels[i].icon = icon
        saveLabels()
        if was { label = labels[i] }
    }
    func addLabel(_ text: String, icon: String? = nil) {
        let name = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(18))
        guard !name.isEmpty else { return }
        if let same = labels.first(where: { $0.name.lowercased() == name.lowercased() }) { label = same; return }
        guard labels.count < 8 else { return }
        let new = Label(name: name, icon: icon ?? building(for: name))
        labels.append(new)
        saveLabels()
        label = new
    }
    /// What fits the name, or else the first one nobody has yet.
    func building(for name: String) -> String { Kind.building(for: name) ?? Self.spare.first { i in !labels.contains { $0.icon == i } } ?? "home" }
    /// Another name for the same kind of work. What was done under the old name moves along, so nothing is counted twice or lost.
    @discardableResult
    func rename(_ l: Label, _ text: String) -> Label? {
        let name = Self.tidy(text, 18)
        guard !name.isEmpty, name != l.name, let i = labels.firstIndex(of: l), !labels.contains(where: { $0 != l && $0.name.lowercased() == name.lowercased() }) else { return nil }
        let was = label == l
        labels[i].name = name
        saveLabels()
        if was { label = labels[i] }
        if sessions.contains(where: { $0.label == l.name }) {
            for n in sessions.indices where sessions[n].label == l.name { sessions[n].label = name }
            saveSessions()
        }
        return labels[i]
    }
    /// Chosen in the welcome.
    func setLabels(_ new: [Label]) { guard !new.isEmpty else { return }; labels = new; saveLabels(); label = new[0] }
    func removeLabel(_ l: Label) {
        guard labels.count > 1 else { return }
        labels.removeAll { $0 == l }
        saveLabels()
    }
    func putBack(_ l: Label, at i: Int) { guard !labels.contains(where: { $0.name == l.name }) else { return }; labels.insert(l, at: min(i, labels.count)); saveLabels() }
    private func saveLabels() { defaults.set(labels.map { [$0.name, $0.icon] }, forKey: "game.labels") }
}

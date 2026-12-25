import Foundation

/// Two more themes each week, on top of the ones that are always there. Finish a session with one while it is here and it is yours.
/// The sets go with the time of year and by the calendar alone, so nothing is asked of a server and every date shown is true.
struct Weekly {
    typealias Pair = (name: String, themes: [Theme])
    static let sets: [Pair] = [
        ("After dark", [.aurora, .moon]), ("Snowed in", [.frost, .cocoa]), ("Sweet shop", [.bubblegum, .caramel]), ("Rainy day", [.puddle, .thunder]), ("In bloom", [.blossom, .lavender]),
        ("Big sky", [.cobalt, .cloud]), ("Seaside", [.lagoon, .sandbar]), ("Campfire", [.ember, .pine]), ("Fruit stand", [.citrus, .melon]), ("Deep space", [.orbit, .comet]),
        ("Orchard", [.apple, .wheat]), ("Trick or treat", [.pumpkin, .phantom]), ("Fireside", [.maple, .plum]),
    ]
    /// Each month has two sets. Its first, third and fifth Monday bring the first one, its second and fourth the other.
    /// A month can end with either of its two, so the next one never begins with one of them, and no set is here two weeks in a row.
    static let year: [(first: String, second: String)] = [
        ("Snowed in", "After dark"), ("Sweet shop", "Snowed in"), ("Rainy day", "Big sky"), ("In bloom", "Rainy day"), ("Big sky", "In bloom"), ("Seaside", "Big sky"),
        ("Campfire", "Seaside"), ("Fruit stand", "Deep space"), ("Orchard", "Campfire"), ("Trick or treat", "Orchard"), ("Fireside", "Orchard"), ("After dark", "Fireside"),
    ]

    private static func calendar(_ zone: TimeZone) -> Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = zone; return c }
    private static let begin = DateComponents(year: 2026, month: 12, day: 21)

    /// Weeks begin on Monday at four in the morning, like every day here.
    /// Counted on the same calendar everywhere, whichever one the Mac shows.
    static func week(_ date: Date, in zone: TimeZone = .current) -> Int {
        let calendar = calendar(zone)
        let day = Daily.day(date, calendar), monday = calendar.date(from: begin)!
        return Int((Double(calendar.dateComponents([.day], from: monday, to: day).day!) / 7).rounded(.down))
    }
    /// The set of the week that `date` is in. The month is the one its Monday is in, so nothing changes on the way to Sunday.
    static func now(_ date: Date, in zone: TimeZone = .current) -> Pair {
        let calendar = calendar(zone), monday = calendar.date(byAdding: .day, value: 7 * week(date, in: zone), to: calendar.date(from: begin)!)!
        let c = calendar.dateComponents([.month, .day], from: monday), month = year[c.month! - 1]
        let name = (c.day! - 1) / 7 % 2 == 0 ? month.first : month.second
        return sets.first { $0.name == name }!
    }

    private let defaults: UserDefaults
    init(defaults: UserDefaults) { self.defaults = defaults }
    private var saved: [String] { defaults.stringArray(forKey: "themes.kept") ?? [] }
    var kept: [Theme] {
        let saved = saved
        return Self.sets.flatMap(\.themes).filter { saved.contains($0.rawValue) }
    }
    /// A session was finished with this one on. What is saved is only ever added to.
    func finished(with t: Theme, at date: Date) {
        guard Self.now(date).themes.contains(t), !kept.contains(t) else { return }
        defaults.set(saved + [t.rawValue], forKey: "themes.kept")
    }
    /// The ones outside this week's two that you can still pick: yours, and the one that is on. Nobody's theme is ever taken off.
    func mine(_ date: Date, on: Theme) -> [Theme] {
        let here = Self.now(date).themes, kept = kept
        return Self.sets.flatMap(\.themes).filter { !here.contains($0) && (kept.contains($0) || $0 == on) }
    }
}

import Foundation

/// Two more themes each week, on top of the ones that are always there. Finish a session with one while it is here and it is yours.
/// The sets take turns by the calendar, so nothing is asked of a server and every date shown is true.
struct Weekly {
    static let sets: [(name: String, themes: [Theme])] = [("After dark", [.aurora, .moon]), ("Fruit stand", [.citrus, .melon]), ("In bloom", [.blossom, .lavender]), ("Big sky", [.cobalt, .cloud])]

    /// Weeks begin on Monday at four in the morning, like every day here.
    /// Counted on the same calendar everywhere, whichever one the Mac shows.
    static func now(_ date: Date, in zone: TimeZone = .current) -> (name: String, themes: [Theme]) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let day = calendar.startOfDay(for: date.addingTimeInterval(-4 * 3600))
        let monday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21))!
        let week = Int((Double(calendar.dateComponents([.day], from: monday, to: day).day!) / 7).rounded(.down))
        return sets[(week % sets.count + sets.count) % sets.count]
    }

    private let defaults: UserDefaults
    init(defaults: UserDefaults) { self.defaults = defaults }
    var kept: [Theme] {
        let saved = defaults.stringArray(forKey: "themes.kept") ?? []
        return Self.sets.flatMap(\.themes).filter { saved.contains($0.rawValue) }
    }
    /// A session was finished with this one on.
    func finished(with t: Theme, at date: Date) {
        guard Self.now(date).themes.contains(t), !kept.contains(t) else { return }
        defaults.set((kept + [t]).map(\.rawValue), forKey: "themes.kept")
    }
    /// The ones outside this week's two that you can still pick: yours, and the one that is on. Nobody's theme is ever taken off.
    func mine(_ date: Date, on: Theme) -> [Theme] {
        let here = Self.now(date).themes
        return Self.sets.flatMap(\.themes).filter { !here.contains($0) && (kept.contains($0) || $0 == on) }
    }
}

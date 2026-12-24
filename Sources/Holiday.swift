import Foundation

/// Christmas comes by itself on the first of December and leaves after New Year's Day, unless you say otherwise in Settings.
enum Holiday: Int, CaseIterable {
    case season, always, off
    var title: String { ["In December", "All year", "Off"][rawValue] }

    static func now(_ date: Date, _ calendar: Calendar = .current) -> Bool {
        let c = calendar.dateComponents([.month, .day], from: date)
        return c.month == 12 || c.month == 1 && c.day == 1
    }
    /// What to say at the top of a fresh day.
    static func greeting(_ date: Date, _ calendar: Calendar = .current) -> String? {
        let c = calendar.dateComponents([.month, .day], from: date)
        switch (c.month, c.day) {
        case (12, 24): return "It's Christmas Eve"
        case (12, 25): return "Merry Christmas"
        case (1, 1): return "Happy New Year"
        default: return nil
        }
    }
}

extension Game {
    var holiday: Holiday {
        get { Holiday(rawValue: store.integer(forKey: "holiday")) ?? .season }
        set { store.set(newValue.rawValue, forKey: "holiday") }
    }
    var festive: Bool { holiday == .always || holiday == .season && Holiday.now(now()) }
}

extension AppDelegate {
    /// Puts Christmas up or away. What you had on before comes back by itself.
    func decorate() {
        let festive = game.festive
        if !festive { game.forgetSanta() }
        sounds.festive = festive
        dressPip()
    }
    func setHoliday(_ h: Holiday) {
        game.holiday = h
        decorate()
        sounds.play(game.festive ? .jingle : .tap)
        today.refresh()
    }
}

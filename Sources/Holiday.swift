import Foundation

/// The days of the year worth dressing up for. They come and go by themselves.
enum Holiday: String, CaseIterable {
    case birthday, newYear, lunar, valentine, easter, july, halloween, harvest, christmas

    /// What to say at the top of a fresh day, on the day itself.
    func greeting(_ date: Date, _ calendar: Calendar = .current, years: Int = 1) -> String? {
        let c = calendar.dateComponents([.month, .day], from: date)
        switch self {
        case .birthday: return "Your town turns \(years < 11 ? ["", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"][years] : "\(years)")"
        case .newYear: return c.month == 1 ? "Happy New Year" : "One last push"
        case .lunar: return Self.lunarDay(date) == 1 ? "Happy Lunar New Year" : nil
        case .valentine: return c.day == 14 ? "Be mine, to-do list" : nil
        case .easter: return calendar.component(.weekday, from: date) == 1 ? "Happy Easter" : nil
        case .july: return "Happy Fourth"
        case .halloween: return c.day == 31 ? "Happy Halloween" : nil
        case .harvest: return calendar.component(.weekday, from: date) == 5 ? "Happy Thanksgiving" : nil
        case .christmas: return c.month != 12 ? "Happy New Year" : c.day == 24 ? "It's Christmas Eve" : c.day == 25 ? "Merry Christmas" : c.day == 31 ? "One last push" : nil
        }
    }
    /// Something only this time of year brings Pip.
    var outfit: Gift? {
        switch self {
        case .christmas: return .santa
        case .halloween: return .witch
        case .easter: return .bunny
        case .valentine: return .hearts
        default: return nil
        }
    }
    /// What stands on the island.
    var pieces: [String] {
        switch self {
        case .christmas: return ["litpine", "bigtree", "snowman", "sleigh"]
        case .halloween: return ["pumpkin", "ghost", "bat"]
        case .harvest: return ["harvest"]
        case .valentine: return ["heart"]
        case .easter: return ["eggs"]
        case .lunar: return ["lantern", "skylantern"]
        default: return []
        }
    }
    var fireworks: Bool { [.birthday, .newYear, .lunar, .july].contains(self) }

    /// `began` is the first thing ever built. Christmas stays up over New Year, so that one only shows where Christmas is not.
    static func on(_ date: Date, began: Date? = nil, calendar: Calendar = .current, region: String? = Locale.current.region?.identifier) -> Holiday? {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        guard let y = c.year, let m = c.month, let d = c.day else { return nil }
        if let began {
            let b = calendar.dateComponents([.year, .month, .day], from: began)
            if b.year! < y, b.month == m, b.day == d { return .birthday }
        }
        switch (m, d) {
        case (12, _), (1, 1): return .christmas
        case (2, 10...14): return .valentine
        case (7, 4) where region == "US": return .july
        case (10, 20...31): return .halloween
        default: break
        }
        if lunarDay(date).map({ $0 <= 5 }) == true { return .lunar }
        if let sunday = easter(y, calendar), let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: sunday).day, (0...6).contains(days) { return .easter }
        if region == "US", m == 11, let first = calendar.date(from: DateComponents(year: y, month: 11, day: 1)) {
            let thursday = 1 + (5 - calendar.component(.weekday, from: first) + 7) % 7 + 21
            if (thursday - 6...thursday).contains(d) { return .harvest }
        }
        return nil
    }
    /// The day of the first month in the Chinese calendar, if it is that month.
    private static func lunarDay(_ date: Date) -> Int? {
        let c = Calendar(identifier: .chinese).dateComponents([.month, .day], from: date)
        return c.month == 1 && c.isLeapMonth != true ? c.day : nil
    }
    private static func easter(_ y: Int, _ calendar: Calendar) -> Date? {
        let a = y % 19, b = y / 100, c = y % 100, d = (19 * a + b - b / 4 - (b - (b + 8) / 25 + 1) / 3 + 15) % 30
        let e = (32 + 2 * (b % 4) + 2 * (c / 4) - d - c % 4) % 7, f = d + e - 7 * ((a + 11 * d + 22 * e) / 451) + 114
        return calendar.date(from: DateComponents(year: y, month: f / 31, day: f % 31 + 1))
    }

    /// The switch in Settings.
    enum Choice: Int, CaseIterable {
        case calendar, christmas, off
        var title: String { ["On the day", "Always Christmas", "Off"][rawValue] }
    }
}

extension Game {
    var holidays: Holiday.Choice {
        get { Holiday.Choice(rawValue: store.integer(forKey: "holiday")) ?? .calendar }
        set { store.set(newValue.rawValue, forKey: "holiday") }
    }
    var holiday: Holiday? {
        switch holidays {
        case .off: return nil
        case .christmas: return .christmas
        case .calendar: return Holiday.on(now(), began: sessions.first?.at)
        }
    }
    /// What to say at the top of a fresh day.
    var greeting: String {
        let date = now(), c = Calendar.current
        if let g = holiday?.greeting(date, years: c.component(.year, from: date) - c.component(.year, from: sessions.first?.at ?? date)) { return g }
        switch c.component(.hour, from: date) { case 4..<12: return "Good morning"; case 12..<17: return "Good afternoon"; default: return "Good evening" }
    }
}

extension AppDelegate {
    /// Puts a holiday up or away. What you had on before comes back by itself.
    func decorate() {
        game.turnSeason()
        sounds.festive = game.holiday == .christmas
        dressPip()
    }
    func setHolidays(_ h: Holiday.Choice) {
        game.holidays = h
        decorate()
        sounds.play(sounds.festive ? .jingle : .tap)
        today.refresh()
    }
}

import Foundation

/// A real day in the world: one plain line and the official page it comes from. The town gives it a small touch.
struct Moment: Equatable {
    /// What the town may put up for it, all from things it already has.
    enum Look: String, CaseIterable {
        /// Bunting on the hall.
        case bunting
        /// Lights on the bank.
        case lights
        /// The blimp with a banner.
        case banner
    }
    let id: String, topic: Topic, date: Date, line: String, link: URL, look: Look
}

/// The days themselves. Some come around by rule and never run out. The others were copied from the official calendars
/// named below and simply stop after the last one, so a new list once a year is all the upkeep there is (see PAPER.md).
enum Moments {
    // Checked on December 24, 2026.
    /// The second day of each meeting, when the decision comes out. The meeting of October 26 and 27, 2027 decides no rate, so it is not here.
    static let fed = ["2027-01-27", "2027-03-17", "2027-04-28", "2027-06-09", "2027-07-28", "2027-09-15", "2027-11-17", "2028-01-26"]
    static let jobs = ["2027-01-08", "2027-02-05", "2027-03-05", "2027-04-02", "2027-05-07", "2027-06-04", "2027-07-02", "2027-08-06", "2027-09-03", "2027-10-08", "2027-11-05", "2027-12-03"]
    static let prices = ["2027-01-13", "2027-02-11", "2027-03-10", "2027-04-13", "2027-05-12", "2027-06-10", "2027-07-14", "2027-08-11", "2027-09-14", "2027-10-14", "2027-11-10", "2027-12-10"]

    private static let washington = TimeZone(identifier: "America/New_York")!
    private static func calendar(_ zone: TimeZone) -> Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = zone; return c }
    /// The day it is for someone in `zone`, turning over at 4 in the morning like every day here.
    private static func day(_ date: Date, _ zone: TimeZone) -> DateComponents { let c = calendar(zone); return c.dateComponents([.year, .month, .day, .weekday], from: Daily.day(date, c)) }
    /// A time of day in Washington.
    private static func instant(_ s: String, _ hour: Int, _ minute: Int) -> Date {
        let n = s.split(separator: "-").compactMap { Int($0) }
        return calendar(washington).date(from: DateComponents(year: n[0], month: n[1], day: n[2], hour: hour, minute: minute))!
    }

    /// The one for this day, if there is one. When two fall together the rarer one goes first.
    static func on(_ date: Date, for topics: [Topic], in zone: TimeZone = .current) -> Moment? {
        let today = day(date, zone), (y, m, d) = (today.year!, today.month!, today.day!)
        let noon = calendar(zone).date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
        func moment(_ id: String, _ topic: Topic, _ at: Date, _ line: String, _ link: String, _ look: Moment.Look) -> Moment {
            Moment(id: "\(id)-" + String(format: "%04d-%02d-%02d", y, m, d), topic: topic, date: at, line: line, link: URL(string: link)!, look: look)
        }
        /// Something said at one moment in Washington falls on the day it is then where you are.
        func said(_ list: [String], _ hour: Int, _ minute: Int) -> Date? { list.map { instant($0, hour, minute) }.first { let t = day($0, zone); return (t.year, t.month, t.day) == (y, m, d) } }
        /// The numbers are always about the month before.
        func month(before at: Date) -> String { DateFormatter.english.monthSymbols[(calendar(washington).component(.month, from: at) + 10) % 12] }

        if topics.contains(.politics) {
            if let n = congress(y, m, d) { return moment("congress", .politics, noon, "The \(ordinal(n)) Congress begins today.", "https://history.house.gov/Institution/Session-Dates/All/", .bunting) }
            if isElection(y, m, d) { return moment("election", .politics, noon, y % 2 == 0 ? "It's Election Day." : "It's Election Day in some states.", "https://www.usa.gov/when-to-vote", .bunting) }
        }
        guard topics.contains(.business) else { return nil }
        if let at = said(fed, 14, 0) { return moment("fed", .business, at, "The Fed decides on interest rates today.", "https://www.federalreserve.gov/monetarypolicy/fomccalendars.htm", .lights) }
        if let at = said(jobs, 8, 30) { return moment("jobs", .business, at, "The jobs report for \(month(before: at)) comes out today.", "https://www.bls.gov/schedule/news_release/empsit.htm", .banner) }
        if let at = said(prices, 8, 30) { return moment("prices", .business, at, "Inflation numbers for \(month(before: at)) come out today.", "https://www.bls.gov/schedule/news_release/cpi.htm", .banner) }
        if isEarnings(noon, zone) { return moment("earnings", .business, noon, "Earnings season is on.", "https://www.sec.gov/search-filings", .lights) }
        return nil
    }

    // MARK: By rule

    /// The terms of a new Congress begin on January 3 of every odd year (20th Amendment). A law can move the first meeting, not this.
    static func congress(_ y: Int, _ m: Int, _ d: Int) -> Int? { m == 1 && d == 3 && y % 2 != 0 ? (y - 1789) / 2 + 1 : nil }
    /// The Tuesday after the first Monday in November (2 U.S.C. 7). In odd years only some states vote.
    static func isElection(_ y: Int, _ m: Int, _ d: Int) -> Bool {
        guard m == 11, (2...8).contains(d) else { return false }
        let c = calendar(washington)
        return c.component(.weekday, from: c.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!) == 3
    }
    /// Most large companies report in the three weeks after the middle of January, April, July and October. Weekdays only.
    static func isEarnings(_ date: Date, _ zone: TimeZone) -> Bool {
        let c = calendar(zone), n = c.dateComponents([.year, .month, .day, .weekday], from: date)
        guard (2...6).contains(n.weekday!) else { return false }
        let first = n.day! >= 15 ? n.month! : n.month! - 1 // the 15th it could have started on
        guard [1, 4, 7, 10].contains(first) else { return false }
        let start = c.date(from: DateComponents(year: n.year!, month: first, day: 15))!
        return c.dateComponents([.day], from: start, to: c.startOfDay(for: date)).day! < 21
    }
    static func ordinal(_ n: Int) -> String { "\(n)" + ((11...13).contains(n % 100) ? "th" : [1: "st", 2: "nd", 3: "rd"][n % 10] ?? "th") }
}

extension DateFormatter {
    /// For month names in the app's own sentences, whatever the Mac is set to.
    static let english: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); return f }()
}

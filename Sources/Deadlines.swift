import EventKit
import Foundation

/// The big things coming up, typed the way you would say them: "essay Jan 14", "final exam in 3 days".
/// They can also be picked out of the Mac's own calendar, which includes Google's when that account is added to it.
final class Deadlines {
    struct Deadline: Equatable { var title: String, day: Date, label: String }
    private let defaults: UserDefaults
    var calendar = Calendar.current, now: () -> Date = Date.init
    private var all: [Deadline]

    init(defaults: UserDefaults) {
        self.defaults = defaults
        all = []
        load()
    }
    func load() {
        all = (defaults.array(forKey: "deadlines") as? [[String: Any]] ?? []).compactMap {
            guard let t = $0["title"] as? String, let d = $0["day"] as? Double else { return nil }
            return Deadline(title: t, day: Date(timeIntervalSince1970: d), label: $0["label"] as? String ?? "")
        }
    }
    private func save() { defaults.set(all.map { ["title": $0.title, "day": $0.day.timeIntervalSince1970, "label": $0.label] as [String: Any] }, forKey: "deadlines") }

    /// Soonest first. One that has passed is gone by itself.
    var coming: [Deadline] { all.filter { days($0) >= 0 }.sorted { $0.day < $1.day } }
    /// The one that matters for this kind of work, or else the soonest of all.
    func next(for label: String) -> Deadline? { coming.first { $0.label == label } ?? coming.first }
    func days(_ d: Deadline) -> Int { calendar.dateComponents([.day], from: calendar.startOfDay(for: now()), to: calendar.startOfDay(for: d.day)).day ?? 0 }

    func add(_ d: Deadline) {
        all.removeAll { $0.title.lowercased() == d.title.lowercased() || days($0) < 0 }
        all.append(d)
        save()
    }
    func remove(_ d: Deadline) { all.removeAll { $0 == d }; save() }

    func when(_ d: Deadline) -> String {
        switch days(d) { case 0: "today"; case 1: "tomorrow"; case let n where n < 21: "in \(n) days"; case let n: "in \(Int((Double(n) / 7).rounded())) weeks" }
    }
    func line(_ d: Deadline) -> String { (days(d) < 2 ? named(d) : d.title) + " " + when(d) }
    /// "Essay is", "Finals are".
    private func named(_ d: Deadline) -> String { d.title + (d.title.hasSuffix("s") && !["ss", "us", "is", "cs"].contains(d.title.suffix(2)) ? " are" : " is") }
    /// The same, with a raised eyebrow.
    func nudge(_ d: Deadline) -> String {
        let n = days(d), t = named(d)
        switch n {
        case 0: return "\(t) today. Today today."
        case 1: return "\(t) tomorrow. Tick tock."
        case ...3: return "\(t) \(n) days out. I'm counting."
        case ...7: return "\(t) \(n) days out. That's this week."
        case ...21: return "\(t) \(n) days out. They go fast."
        default: return "\(t) \(n) days out. It won't do itself."
        }
    }

    // MARK: Reading what was typed

    func read(_ typed: String, label: String) -> Deadline? {
        var text = typed.trimmingCharacters(in: .whitespacesAndNewlines), day: Date?
        let today = calendar.startOfDay(for: now())
        if let m = text.firstMatch(of: #/(?i)\bin (\d+|a|an|one|two|three|four|five|six) (day|week|month)s?\b/#) {
            let words = ["a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6]
            let n = Int(m.1) ?? words[m.1.lowercased()] ?? 1
            day = calendar.date(byAdding: m.2.lowercased() == "month" ? .month : .day, value: m.2.lowercased() == "week" ? min(n, 500) * 7 : min(n, 3000), to: today)
            text.removeSubrange(m.range)
        } else if let m = text.firstMatch(of: #/(?i)\b(today|tonight|tomorrow|tmrw)\b/#) {
            day = calendar.date(byAdding: .day, value: m.1.lowercased().hasPrefix("tod") || m.1.lowercased() == "tonight" ? 0 : 1, to: today)
            text.removeSubrange(m.range)
        } else if let m = text.firstMatch(of: #/(?i)\b(next )?(sun|mon|tue|wed|thu|fri|sat)(day|s|sday|nesday|rs|rsday|urday)?\s*$/#),
                  let i = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"].firstIndex(of: m.2.lowercased()) {
            // The coming one. "Next Friday" is the Friday after this week's.
            var ahead = (i + 1 - calendar.component(.weekday, from: today) + 7) % 7
            if ahead == 0 { ahead = 7 } else if m.1 != nil, i >= calendar.component(.weekday, from: today) { ahead += 7 }
            day = calendar.date(byAdding: .day, value: ahead, to: today)
            text.removeSubrange(m.range)
        } else if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue),
                  let m = detector.matches(in: text, range: NSRange(text.startIndex..., in: text)).last, let r = Range(m.range, in: text), let date = m.date {
            day = calendar.startOfDay(for: date)
            // "Jan 14" said in December means the next one.
            while let d = day, d < today, let later = calendar.date(byAdding: .year, value: 1, to: d) { day = later }
            text.removeSubrange(r)
        }
        guard let day else { return nil }
        text = text.replacing(#/(?i)\s+(is|due|on|by|at|for|this|next|the)\s*$/#, with: "").replacing(#/(?i)\s+(is|due|on|by|this|next)\s*$/#, with: "")
        text = text.trimmingCharacters(in: CharacterSet(charactersIn: " ,.:;-–—"))
        return Deadline(title: text.isEmpty ? "The big day" : text.prefix(1).uppercased() + String(text.dropFirst().prefix(39)), day: day, label: label)
    }

    // MARK: The calendar

    private lazy var store = EKEventStore()
    static var allowed: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }
    static var refused: Bool { [.denied, .restricted, .writeOnly].contains(EKEventStore.authorizationStatus(for: .event)) }
    func ask(_ done: @escaping (Bool) -> Void) { store.requestFullAccessToEvents { ok, _ in DispatchQueue.main.async { done(ok) } } }

    /// Only things that sound like one: an exam, an interview, something due. Looked at when you ask, never kept.
    func found(label: String) -> [Deadline] {
        guard Self.allowed, let end = calendar.date(byAdding: .day, value: 90, to: now()) else { return [] }
        var seen = Set(all.map { $0.title.lowercased() })
        return store.events(matching: store.predicateForEvents(withStart: now(), end: end, calendars: nil))
            .sorted { $0.startDate < $1.startDate }
            .filter { Self.sounds($0.title ?? "") && seen.insert($0.title.lowercased()).inserted }
            .prefix(12).map { Deadline(title: String($0.title.prefix(40)), day: $0.startDate, label: label) }
    }
    static func sounds(_ title: String) -> Bool {
        title.contains(#/(?i)\b(due|deadline|exams?|final|finals|midterms?|quiz|test|interview|superday|application|apply|submit|submission|presentation|pitch|case comp\w*|case competition|project|paper|essay|launch|closes)\b/#)
    }
}

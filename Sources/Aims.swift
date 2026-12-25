import Foundation

/// One thing to finish, instead of only a time to sit through. When the time is up,
/// not yet means a little more and then moving on, so nothing eats the whole evening. It learns how good your guesses are.
final class Aims {
    struct Record: Equatable { var at: Date, text: String, guess: Double, spent: Double, done: Bool }
    /// `before` is time from earlier rounds on the same thing. `built` means it has put up its home already.
    struct Aim: Equatable { var text: String, guess: Double, before = 0.0, round = 1, built = false
        /// The round that is over, while it is not yet known if it got done.
        var spent = 0.0
    }

    static let last: Double = 300, more: Double = 600
    private let defaults: UserDefaults
    private(set) var now: Aim? { didSet { save() } }
    private(set) var records: [Record]

    init(defaults: UserDefaults) {
        self.defaults = defaults
        records = []
        load()
    }
    func load() {
        records = (defaults.array(forKey: "aims") as? [[String: Any]] ?? []).compactMap {
            guard let at = $0["at"] as? Double, let text = $0["text"] as? String, let guess = $0["guess"] as? Double, let spent = $0["spent"] as? Double else { return nil }
            return Record(at: Date(timeIntervalSince1970: at), text: text, guess: guess, spent: spent, done: $0["done"] as? Bool ?? false)
        }
        if let d = defaults.dictionary(forKey: "aim"), let text = d["text"] as? String, let guess = d["guess"] as? Double {
            now = Aim(text: text, guess: guess, before: d["before"] as? Double ?? 0, round: d["round"] as? Int ?? 1,
                      built: d["built"] as? Bool ?? false, spent: d["spent"] as? Double ?? 0)
        }
    }
    private func save() {
        guard let a = now else { return defaults.removeObject(forKey: "aim") }
        defaults.set(["text": a.text, "guess": a.guess, "before": a.before, "round": a.round, "built": a.built, "spent": a.spent] as [String: Any], forKey: "aim")
    }

    func begin(_ text: String, guess: Double) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        now = t.isEmpty ? nil : Aim(text: t.prefix(1).uppercased() + String(t.dropFirst().prefix(59)), guess: guess)
    }

    func built() { now?.built = true }
    func over(worked: Double) { now?.spent = worked }
    /// Not over after all.
    func on() { now?.spent = 0 }
    func again(worked: Double) { now?.spent = 0; now?.before += worked; now?.round += 1 }

    /// Over, one way or the other. Something dropped in the first minutes was never really tried.
    @discardableResult
    func close(done: Bool, worked: Double) -> Record? {
        guard let a = now else { return nil }
        now = nil
        let r = Record(at: Date(), text: a.text, guess: a.guess, spent: (a.before + worked).rounded(), done: done)
        guard done || r.spent >= 180 else { return nil }
        records = (records + [r]).suffix(400)
        defaults.set(records.map { ["at": $0.at.timeIntervalSince1970, "text": $0.text, "guess": $0.guess, "spent": $0.spent, "done": $0.done] as [String: Any] }, forKey: "aims")
        return r
    }

    // MARK: Looking back

    /// The last thing left unfinished on a day, unless it got done or was picked up again since.
    func unfinished(on d: String, day: (Date) -> String) -> Record? {
        func same(_ a: String, _ b: String) -> Bool { a.caseInsensitiveCompare(b) == .orderedSame }
        guard let i = records.lastIndex(where: { !$0.done && day($0.at) == d }), !records[(i + 1)...].contains(where: { same($0.text, records[i].text) }) else { return nil }
        return records[i]
    }

    /// How long things take next to the guess: 1.4 is almost half as long again. The middle one of the last twenty, once there are three.
    var pace: Double? {
        let r = records.filter { $0.done && $0.guess > 0 }.suffix(20).map { $0.spent / $0.guess }.sorted()
        return r.count < 3 ? nil : r[r.count / 2]
    }
    /// What this would really take, going by the others. Only when that is worth knowing.
    func likely(_ guess: Double) -> Double? {
        guard let p = pace, p > 1.12 else { return nil }
        let m = (guess * p / 300).rounded(.up) * 300
        return m > guess ? m : nil
    }
}

/// "min" or "hours", which only make sense in a time. "Plan the day" is fine.
private func isUnit(_ w: String) -> Bool {
    if let known = units[w] { return known }
    let unit = w.count > 2 && !w.lowercased().hasPrefix("day") && w.allSatisfy(\.isLetter) && understand(w) == understand("1 " + w) && understand(w) != nil && understand("5 " + w) != understand("5") || ["min", "mins", "minute", "minutes"].contains(w.lowercased())
    units[w] = unit
    return unit
}
/// Asked about every word again with every key you press.
private var units: [String: Bool] = [:]

/// Takes the thing to finish out of "25 outline the essay" or "outline the essay in 40 min".
/// Nil when it is only a time, a label or nonsense.
func splitAim(_ typed: String, _ game: Game) -> (time: String, aim: String)? {
    if let last, last.typed == typed, last.labels == game.labels { return last.split }
    let split = readAim(typed, game)
    last = (typed, game.labels, split)
    return split
}
/// Every key you press asks a few times about the same words.
private var last: (typed: String, labels: [Label], split: (time: String, aim: String)?)?

/// What comes after "open" or "count up" when that is the time: "open outline the essay". In "open the case" and "open up the model" it is
/// the thing to do itself.
private func openAim(_ words: [String]) -> String? {
    let w = words.map { $0.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ",:")) }
    let n = w[0] == "open" || w[0] == "countup" ? 1 : w[0] == "count" && w[1] == "up" ? 2 : 0
    let things: Set<String> = ["the", "a", "an", "my", "our", "his", "her", "their", "your", "this", "that", "these", "those", "up", "new", "all", "every", "and", "with", "to", "in", "it", "house", "mic", "source", "office", "enrollment"]
    guard n > 0, words.count > n, !things.contains(w[n]), !words.dropFirst(n).contains(where: { isTime($0) && $0.contains(#/\d/#) }) else { return nil }
    return words[n...].joined(separator: " ")
}

/// A dash or a line between the time and the words.
private func joins(_ w: String) -> Bool { w.allSatisfy { "-–—:|>=→•*".contains($0) } }

/// A number in front that says how many or which one, and not how long: "20 pages", "500 words", "2025 taxes", "2nd draft", "10-K analysis".
private func counts(_ words: ArraySlice<String>) -> Bool {
    let things: Set<String> = ["pages", "words", "miles", "km", "chapters", "slides", "questions", "problems", "reps", "laps", "pushups", "situps", "pullups", "squats", "lines", "paragraphs", "flashcards", "cards"], w = words.first!.lowercased()
    return (Double(w) ?? 0) > 180 || words.count > 1 && Double(w) != nil && things.contains(words.dropFirst().first!.lowercased().filter(\.isLetter)) || w.wholeMatch(of: #/\d+(?:st|nd|rd|th|k|-k|d|x\d+)/#) != nil
}

/// Where the time at the end starts: "in 40 min", "until 3pm", "for 30". A number alone is only one when it looks like a length ("essay 45"),
/// and not when it says which one ("read chapter 30").
private func lastTime(_ words: [String]) -> Int? {
    let which: Set<String> = ["chapter", "chapters", "ch", "page", "pages", "p", "pp", "set", "pset", "problem", "problems", "question", "questions", "q", "lecture", "unit", "lesson", "module", "week", "day", "part", "section", "step", "level", "lab", "assignment", "case",
        "exercise", "exercises", "ex", "article", "act", "book", "volume", "appendix", "verse", "psalm", "episode", "season", "version", "v", "issue", "ticket", "pr", "task", "item", "items", "slide", "slides", "line", "lines", "number", "no", "nr", "room", "route", "rule", "figure", "table",
        "round", "grade", "age", "year", "top", "last", "next", "first", "under", "over", "to", "and", "or", "than", "until", "till", "by", "at", "the", "of", "jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "sept", "oct", "nov", "dec",
        "january", "february", "march", "april", "june", "july", "august", "september", "october", "november", "december"]
    func digits(_ w: String) -> Bool { w.allSatisfy { $0.isASCII && $0.isNumber || $0 == "." } }
    for i in 1..<words.count where isTime(words[i...].joined(separator: " ")) {
        let next = i + 1 < words.count ? words[i + 1].lowercased() : ""
        // "Problem set 4 for 45 min" and "chapter 3 30 min": the first number belongs to the words before it.
        if digits(words[i]), ["for", "in", "within", "by", "until", "till"].contains(next) || next.first?.isNumber == true, isTime(words[(i + 1)...].joined(separator: " ")) { continue }
        if words[i...].joined(separator: " ").contains(#/(?i)\d ?(m|h|s|am|pm)|min|hour|until|till|half|quarter|noon|midnight|\bby \d/#) { return i }
        guard let n = words.last.flatMap(Int.init), (1...180).contains(n), let before = words.dropLast().last(where: { !joins($0) })?.lowercased().trimmingCharacters(in: .punctuationCharacters) else { continue }
        // "10 slides 45" has said how many already.
        if before == "break" || i > 1 && before.hasSuffix("s") && digits(words[i - 2]) && n >= 10 || n >= 10 && n % 5 == 0 && !which.contains(before) { return i }
    }
    return nil
}

private func readAim(_ typed: String, _ game: Game) -> (time: String, aim: String)? {
    var words = typed.split(whereSeparator: \.isWhitespace).map(String.init)
    if let w = words.first, w.hasSuffix(":"), isTime(String(w.dropLast())) { words[0].removeLast() } // "25: outline the essay"
    if words.count > 40 { words = Array(words.prefix(20) + words.suffix(20)) } // a pasted page; a time is at one end or the other
    guard words.count > 1, understand(typed) == nil else { return nil }
    if let rest = openAim(words) {
        // "open school" only says what kind of time it is. "open break" too.
        if let (_, left) = game.purpose(in: rest), left.isEmpty, rest.split(separator: " ").count < 3 { return nil }
        return rest.filter(\.isLetter).count >= 3 ? ("open", rest) : nil
    }
    var time = "", rest: [String] = []
    // Words that may belong to the time ("set 25 minutes") but after it start the thing itself ("25 set up the model").
    let verbs: Set<String> = ["set", "start", "make", "put", "run", "go", "count", "about", "give", "power", "time", "it", "the", "my", "like", "just"]
    /// "Break down the case" is something to do, a break is not.
    func verb(_ i: Int) -> Bool {
        let w = words[i].lowercased(), next = i + 1 < words.count ? words[i + 1].lowercased() : ""
        return verbs.contains(w) || w == "down" && words[i - 1].lowercased() == "break" || w == "break" && next == "down"
    }
    if var n = (1..<words.count).last(where: { isTime(words[..<$0].joined(separator: " ")) }) {
        while n > 1, verb(n - 1), understand(words[..<(n - 1)].joined(separator: " ")) != nil { n -= 1 }
        // "3 practice problems" is a count, not three minutes. So are "20 pages", "2025 taxes", "make 10 slides" and "10 applications 90 min".
        let sure = Double(words[0]) != nil && lastTime(words).map { words[$0...].contains(where: isUnit) } ?? false
        if !counts(words[(n - 1)...]), n > 1 || !isUnit(words[0]) && !sure && (understand(words[0])?.seconds ?? 0) >= 300 { time = words[..<n].joined(separator: " "); rest = Array(words[n...]) }
    }
    if time.isEmpty, let i = lastTime(words) {
        time = words[i...].joined(separator: " "); rest = Array(words[..<i])
        while let w = rest.last?.lowercased(), ["in", "for", "by", "at", "within", "before"].contains(w) || joins(w) { rest.removeLast() }
        while let w = rest.last, w.count > 1, ",:;".contains(w.last!) { rest[rest.count - 1].removeLast() }
        if rest.isEmpty || rest.allSatisfy(isUnit) || rest.last?.lowercased() == "to" { return nil } // "min 5 sec", "from 2pm to 4pm"
    }
    if time.isEmpty { // "finish the outline" takes the usual time, but a time gone wrong is not a goal
        // "Second draft" and "office hours" have nothing to do with a length.
        let plain: Set<String> = ["second", "minute", "minutes", "hours"]
        guard words.allSatisfy({ !isUnit($0) || plain.contains($0.lowercased()) }), !words.contains(where: isUnit) || !words.contains(where: { $0.contains(#/\d/#) || understand($0) != nil && !isUnit($0) }), !words[0].contains(#/^[\d+:-]/#) || (Double(words[0]) ?? 9) < 5 || counts(words[...]) else { return nil }
        rest = words
    }
    if rest.count > 1, joins(rest[0]) { rest.removeFirst() } // "25 - outline the essay", or a line from a list
    if !time.isEmpty, case .add? = understand(time) { return nil }
    let aim = rest.joined(separator: " ")
    // "PR 482" and "hw 3" are short, but say enough.
    guard aim.filter(\.isLetter).count >= 3 || rest.count == 2 && ["hw", "ch", "ps", "pr"].contains(rest[0].lowercased()) && Int(rest[1]) != nil else { return nil }
    if let (purpose, _) = game.purpose(in: typed) {
        // "10 min coffee break" and "45 min school homework" only say what kind of time it is.
        if purpose == .rest, rest.last?.lowercased() == "break" || rest.count < 3 { return nil }
        if case .label(let l) = purpose, rest.count < 3, Kind.only(rest.last?.lowercased() == "open" ? rest.dropLast() : rest, name: l) { return nil }
    }
    return (time, aim)
}

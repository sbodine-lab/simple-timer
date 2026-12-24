import Foundation

/// One thing to finish, instead of only a time to sit through. Halfway, Pip asks if it is going well.
/// If you are stuck you get five more minutes and then move on, so nothing eats the whole evening.
/// Looking back, it knows how often you finish and how good your guesses are.
final class Aims {
    struct Record: Equatable { var at: Date, text: String, guess: Double, spent: Double, done: Bool }
    /// `before` is time from earlier rounds on the same thing. `built` means it has put up its home already.
    struct Aim: Equatable { var text: String, guess: Double, before = 0.0, round = 1, asked = false, stuck = false, built = false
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
                      asked: d["asked"] as? Bool ?? false, stuck: d["stuck"] as? Bool ?? false, built: d["built"] as? Bool ?? false, spent: d["spent"] as? Double ?? 0)
        }
    }
    private func save() {
        guard let a = now else { return defaults.removeObject(forKey: "aim") }
        defaults.set(["text": a.text, "guess": a.guess, "before": a.before, "round": a.round, "asked": a.asked, "stuck": a.stuck, "built": a.built, "spent": a.spent] as [String: Any], forKey: "aim")
    }

    func begin(_ text: String, guess: Double) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        now = t.isEmpty ? nil : Aim(text: t.prefix(1).uppercased() + String(t.dropFirst().prefix(59)), guess: guess)
    }

    /// Halfway through is the moment to ask: late enough to know, early enough to do something about it.
    func due(worked: Double, total: Double) -> Bool {
        guard let a = now, !a.asked, a.round == 1, total >= 600 else { return false }
        return worked >= total / 2
    }
    func asked() { now?.asked = true }
    func stuck() { now?.stuck = true }
    func built() { now?.built = true }
    func over(worked: Double) { now?.spent = worked }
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

    var finished: Int { records.filter(\.done).count }
    /// How long things take next to the guess: 1.4 is almost half as long again. The middle one of the last twenty, once there are three.
    var pace: Double? {
        let r = records.filter { $0.done && $0.guess > 0 }.suffix(20).map { $0.spent / $0.guess }.sorted()
        return r.count < 3 ? nil : r[r.count / 2]
    }
    var paceWords: String {
        guard let p = pace else { return "Pip is learning your pace" }
        return p > 1.12 ? String(format: "usually %.1f× your guess", p) : p < 0.88 ? "usually quicker than you guess" : "right about when you guess"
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

private func readAim(_ typed: String, _ game: Game) -> (time: String, aim: String)? {
    var words = typed.split(whereSeparator: \.isWhitespace).map(String.init)
    if words.count > 40 { words = Array(words.prefix(20) + words.suffix(20)) } // a pasted page; a time is at one end or the other
    guard words.count > 1, understand(typed) == nil else { return nil }
    var time = "", rest: [String] = []
    // Words that may belong to the time ("set 25 minutes") but after it start the thing itself ("25 set up the model").
    let verbs: Set<String> = ["set", "start", "make", "put", "run", "go", "count", "about", "give", "power", "time", "it", "the", "my", "like", "just"]
    if var n = (1..<words.count).last(where: { isTime(words[..<$0].joined(separator: " ")) }) {
        while n > 1, verbs.contains(words[n - 1].lowercased()), understand(words[..<(n - 1)].joined(separator: " ")) != nil { n -= 1 }
        // "3 practice problems" is a count, not three minutes.
        if n > 1 || !isUnit(words[0]) && (understand(words[0])?.seconds ?? 0) >= 300 { time = words[..<n].joined(separator: " "); rest = Array(words[n...]) }
    } else if let i = (1..<words.count).first(where: { isTime(words[$0...].joined(separator: " ")) }) {
        let end = words[i...].joined(separator: " ")
        // "read chapter 3" has no time in it.
        if end.contains(#/(?i)\d ?(m|h|s|am|pm)|min|hour|until|till|half|quarter/#) { time = end; rest = Array(words[..<i]) }
        while let w = rest.last?.lowercased(), ["in", "for", "by", "at", "within"].contains(w) { rest.removeLast() }
    }
    if time.isEmpty { // "finish the outline" takes the usual time, but a time gone wrong is not a goal
        guard !words.contains(where: isUnit), !words[0].contains(#/^[\d+:-]/#) || (Double(words[0]) ?? 9) < 5 else { return nil }
        rest = words
    }
    if !time.isEmpty, case .add? = understand(time) { return nil }
    let aim = rest.joined(separator: " ")
    guard aim.filter(\.isLetter).count >= 3 else { return nil }
    if let (purpose, _) = game.purpose(in: typed) {
        // "10 min coffee break" and "45 min school homework" only say what kind of time it is.
        if purpose == .rest, rest.last?.lowercased() == "break" || rest.count < 3 { return nil }
        if case .label = purpose, rest.count < 3 { return nil }
    }
    return (time, aim)
}

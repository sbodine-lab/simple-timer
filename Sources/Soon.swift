import Foundation

/// What makes the next session worth starting, in a few words: that something is near, never what it is. And what was the best so far, said once, when it happens.
extension Game {
    /// Sessions until the next present, counting the one that brings it.
    /// Nothing while one is waiting to be opened.
    var presentIn: Int? { waiting > 0 ? nil : nextPresent.map { max(1, $0.at - sessions.count) } }
    /// The same for the town: a finished day always puts something up, and some things come by themselves.
    var newsIn: Int? {
        let left = size.rawValue - today.count
        return [left > 0 ? left : nil, Extra.all.map(\.at).filter { $0 > best }.min().map { $0 - best }].compactMap { $0 }.min()
    }
    /// The nearest thing to look forward to. Too far away is not worth a word. `now` is for a session that is already running: then it is this one that brings it.
    func soon(now: Bool = false) -> String? {
        let present = presentIn ?? .max, news = newsIn ?? .max, n = min(present, news)
        guard n <= 6 else { return nil }
        if n == 1 { return (now ? "This one brings " : "The next one brings ") + (present <= news ? "a present" : "something new") }
        return present <= news ? "A present in \(n) more" : "Something new for the town in \(n) more"
    }

    /// Something never done before, for the session that did it. Not in the first days, when everything is a first.
    func record(_ s: Session) -> String? {
        guard let i = sessions.lastIndex(of: s), i >= 5 else { return nil }
        let earlier = sessions[..<i], d = day(of: s)
        var counts: [String: Int] = [:]
        for e in sessions[...i] { counts[day(of: e), default: 0] += 1 }
        let here = counts[d] ?? 0
        if let goal = goals[d], here == goal, case let r = runs(counts), r.count > 1, let now = r.last, let most = r.dropLast().max(), most >= 3, now == most + 1 { return "Your longest streak yet" }
        if let most = earlier.map(\.seconds).max(), s.seconds >= most + 60 { return "Your longest one yet" }
        let most = counts.filter { $0.key != d }.values.max() ?? 0
        if here >= 3, here == most + 1 { return "Your biggest day yet" }
        return nil
    }
    /// How long each streak was, oldest first, with the same free day off as `streak`.
    private func runs(_ counts: [String: Int]) -> [Int] {
        let read = ISO8601DateFormatter()
        read.formatOptions = [.withFullDate]
        let met = counts.filter { d, n in goals[d].map { n >= $0 } ?? false }.keys.compactMap(read.date).map { Int(($0.timeIntervalSince1970 / 86400).rounded()) }.sorted()
        var all: [Int] = [], last = Int.min / 2, off = Int.min / 2
        for d in met {
            if d == last + 1 { all[all.count - 1] += 1 } else if d == last + 2, d - 1 - off >= 7 { all[all.count - 1] += 1; off = d - 1 } else { all.append(1); off = Int.min / 2 }
            last = d
        }
        return all
    }
}

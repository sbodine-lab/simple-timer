import Foundation

/// What a typed phrase means.
enum Request: Equatable {
    /// `exact` is true when seconds were asked for, so the timer shows them.
    case run(Double, exact: Bool)
    case until(Double)   // seconds from now to a clock time
    case add(Double)     // change the running timer
    case open            // counts up until you stop it
    var seconds: Double { switch self { case .run(let s, _), .until(let s), .add(let s): s; case .open: 0 } }
}

/// Reads times the way people write them: "54min and 2sec", "an hour and a half",
/// "twenty five", "1:30", "3:45pm", "until noon", "+5".
func understand(_ text: String, now: Date = Date(), calendar: Calendar = .current) -> Request? {
    guard text.count < 200 else { return nil } // nobody says a time like that
    // Other keyboards have other digits, "３pm" or "٣pm", and they are the same numbers.
    var s = String(text.lowercased().map { c in c.isASCII ? c : c.unicodeScalars.count == 1 && c.unicodeScalars.first!.properties.generalCategory == .decimalNumber ? c.wholeNumberValue.map { Character(String($0)) } ?? c : c })
    for (a, b) in [("½", " 1/2"), ("¼", " 1/4"), ("¾", " 3/4"), ("⁄", "/"), ("’", "'"), ("′", "'"), ("“", "\""), ("”", "\""), ("″", "\""),
                   ("−", "-"), ("–", "-"), ("&", " and "), ("o'clock", " oclock "), ("''", "\"")] {
        s = s.replacingOccurrences(of: a, with: b)
    }
    s = s.replacing(#/[!?;~]/#, with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    if s.wholeMatch(of: openWords) != nil { return .open }
    if let t = endTime(s, now, calendar) { return .until(min(max(t, 1), maxDuration)) }

    var sign = 0.0
    if let c = s.first, "+-".contains(c) { sign = c == "+" ? 1 : -1; s.removeFirst() }
    for word in ["add ", "plus ", "another ", "extend by ", "extend "] where s.hasPrefix(word) { sign = 1; s.removeFirst(word.count) }
    if s.contains(#/\b(?:more|longer)\b/#) { sign = 1; s = s.replacing(#/\b(?:more|longer)\b/#, with: " ") }
    guard let (seconds, exact) = duration(s) else { return nil }
    if sign != 0 { return .add(sign * min(seconds, maxDuration)) }
    return .run(min(seconds, maxDuration), exact: exact)
}

/// "open", or as much as it takes. Alone it is what you meant; in front of other words "go" and "open" are usually verbs, see `openAim`.
private let openWords = #/open|open ?end(?:ed)?|open timer|go|just go|count(?:ing)? ?up|count ?up timer|stop ?watch/#

/// Whether it is a time at all. Remembered, because typing a goal asks it about the same words with every key.
func isTime(_ s: String) -> Bool {
    guard s.utf8.count < 800 else { return false } // a page somebody pasted is not worth remembering
    if let known = times[s] { return known }
    if times.count > 2000 { times = [:] }
    let time = understand(s).map { $0 != .open } ?? false
    times[s] = time
    return time
}
private var times: [String: Bool] = [:]

/// Just the length, for places where a clock time makes no sense.
func parseDuration(_ text: String) -> Double? {
    if case .run(let s, _)? = understand(text) { s } else { nil }
}

// MARK: Clock times

private func endTime(_ text: String, _ now: Date, _ calendar: Calendar) -> Double? {
    var s = text.replacingOccurrences(of: "a.m.", with: "am").replacingOccurrences(of: "p.m.", with: "pm")
        .replacing(#/\s+/#, with: " ").trimmingCharacters(in: .whitespaces)
    var marked = false
    if let m = s.prefixMatch(of: #/(?:(?:ends?|ending|stop|go|run|timer|set|from now|a|for|me) )*(?:until|untill|till|til|at|by|@)\s*/#) {
        marked = true
        s.removeSubrange(m.range)
    }
    if s.contains("oclock") { marked = true; s = s.replacingOccurrences(of: "oclock", with: "").replacing(#/\s+/#, with: " ").trimmingCharacters(in: .whitespaces) }

    // "Half past two", "until two thirty".
    s = s.split(separator: " ").map { w in numberWords[String(w)].flatMap { (1...12).contains($0) || $0 == 15 || $0 == 20 || $0 == 30 ? String(Int($0)) : nil } ?? String(w) }.joined(separator: " ")

    func next(_ hour: Int, _ minute: Int) -> Double? {
        calendar.nextDate(after: now, matching: DateComponents(hour: hour, minute: minute, second: 0), matchingPolicy: .nextTime)?
            .timeIntervalSince(now)
    }
    /// Without am or pm, whichever comes first.
    func at(_ hour: Int, _ minute: Int, _ half: Substring?) -> Double? {
        guard minute >= 0, minute < 60 else { return nil }
        if let half {
            guard (1...12).contains(hour) else { return nil }
            return next(hour % 12 + (half.hasPrefix("p") ? 12 : 0), minute)
        }
        guard (0...24).contains(hour) else { return nil }
        if hour == 0 || hour > 12 { return next(hour % 24, minute) }
        return [next(hour % 12, minute), next(hour % 12 + 12, minute)].compactMap { $0 }.min()
    }

    if s == "noon" || s == "midday" { return next(12, 0) }
    if s == "midnight" { return next(0, 0) }
    if let m = s.wholeMatch(of: #/(\d{1,2})(?:[:.h]?(\d{2}))? ?(am|pm|a|p)/#), let hour = Int(m.1) { return at(hour, m.2.flatMap { Int($0) } ?? 0, m.3) }
    if marked, let m = s.wholeMatch(of: #/(\d{1,2})(?:[:.h ]?(\d{2}))?/#), let hour = Int(m.1) { return at(hour, m.2.flatMap { Int($0) } ?? 0, nil) }
    if let m = s.wholeMatch(of: #/(?:a )?(half|quarter|\d{1,2})(?: minutes?| mins?)? (past|after|to|before|of) (\d{1,2}|noon|midnight) ?(am|pm)?/#) {
        guard let minutes = m.1 == "half" ? 30 : m.1 == "quarter" ? 15 : Int(m.1), let hour = m.3 == "noon" ? 12 : m.3 == "midnight" ? 0 : Int(m.3), (1..<60).contains(minutes), hour <= 24 else { return nil }
        let half: Substring? = m.3 == "noon" ? "pm" : m.4
        if m.2 == "past" || m.2 == "after" { return at(hour, minutes, half) }
        // "10 to 3" is an hour earlier with 50 minutes; 12 hours of ambiguity are settled the same way.
        guard let end = at(hour, 0, half) else { return nil }
        let t = end - Double(minutes) * 60
        return t > 0 ? t : t + (half == nil && hour >= 1 && hour <= 12 ? 43_200 : 86_400)
    }
    return nil
}

// MARK: Lengths

private let numberWords: [String: Double] = [
    "zero": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10,
    "eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14, "fifteen": 15, "sixteen": 16, "seventeen": 17, "eighteen": 18,
    "nineteen": 19, "twenty": 20, "thirty": 30, "forty": 40, "fourty": 40, "fifty": 50, "sixty": 60, "seventy": 70, "eighty": 80,
    "ninety": 90, "couple": 2, "few": 3, "dozen": 12,
]
/// Things people time so often that the name is enough. A length next to it wins: "20 min nap" is twenty minutes.
private let named: [String: Double] = ["pomodoro": 1500, "pomo": 1500, "tea": 240, "egg": 420, "eggs": 420, "nap": 1200, "ramen": 180]
private let filler: Set<String> = [
    "for", "in", "timer", "time", "set", "start", "please", "pls", "of", "the", "about", "around", "like", "me", "my", "now", "from",
    "ish", "countdown", "count", "down", "go", "just", "exactly", "make", "it", "put", "on", "give", "power", "break", "boiled", "cup", "run", "to",
]

private func unit(_ w: String) -> Double? {
    switch w {
    case "h", "hr", "hrs", "hour", "hours": return 3600
    case "m", "mn", "mns", "min", "mins", "minute", "minutes": return 60
    case "s", "sec", "secs", "second", "seconds": return 1
    case "day", "days": return 86_400 // no "d": a "3D model" is not three days
    default: break
    }
    // Close enough: "mintues", "secnds", "huors".
    guard w.count >= 4 else { return nil }
    for (name, value) in [("minutes", 60.0), ("minute", 60), ("mins", 60), ("seconds", 1), ("second", 1), ("secs", 1), ("hours", 3600), ("hour", 3600)]
    where w.first == name.first && distance(w, name) <= (name.count > 5 ? 2 : 1) { return value }
    return nil
}

/// Letters added, dropped, changed or swapped to get from one word to the other.
private func distance(_ a: String, _ b: String) -> Int {
    let a = Array(a), b = Array(b)
    var d = Array(repeating: Array(repeating: 0, count: b.count + 1), count: a.count + 1)
    for i in 0...a.count { d[i][0] = i }
    for j in 0...b.count { d[0][j] = j }
    for i in 1...a.count {
        for j in 1...b.count {
            d[i][j] = min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            if i > 1, j > 1, a[i - 1] == b[j - 2], a[i - 2] == b[j - 1] { d[i][j] = min(d[i][j], d[i - 2][j - 2] + 1) }
        }
    }
    return d[a.count][b.count]
}

private struct Part { var value: Double; var unit: Double?; var isFraction = false; var bareUnit = false }

private func duration(_ text: String) -> (Double, exact: Bool)? {
    if text.contains("..") { return nil }
    var s = text
    s = s.replacing(#/(\d)'(?!')/#) { "\($0.1) m " }
    s = s.replacing(#/(\d)\"/#) { "\($0.1) s " }
    s = s.replacing(#/(\d),(\d{1,2})(?!\d)/#) { "\($0.1).\($0.2)" } // 1,5 hours
    s = s.replacing(#/(\d|[a-z])-(?=[a-z])/#) { "\($0.1) " }           // 10-minute, twenty-five
    s = s.replacing(#/,/#, with: " ").replacing(#/\.(?!\d)/#, with: " ")

    var parts: [Part] = []
    var usual: Double? // what a name alone would take
    var value: Double?, article = false, joined = false, fromWord = false, isFraction = false
    func flush() {
        if let v = value { parts.append(Part(value: v, unit: nil, isFraction: isFraction)) }
        value = nil; article = false; joined = false; fromWord = false; isFraction = false
    }
    func fraction(_ f: Double) {
        if let v = value, !article { value = joined ? v + f : v * f } else { value = f; isFraction = true }
        article = false; joined = false; fromWord = false
    }

    var rest = Substring(s)
    while !rest.isEmpty {
        if let m = rest.prefixMatch(of: #/\s+/#) { rest.removeSubrange(m.range); continue }
        if let m = rest.prefixMatch(of: #/(\d*)((?::\d{1,2}){1,2})(?![\d:.])/#) {
            // 1:30 is minutes and seconds unless it says hours.
            rest.removeSubrange(m.range)
            flush()
            let bits = ([m.1] + m.2.dropFirst().split(separator: ":")).map { Double($0) ?? 0 }
            guard bits.dropFirst().allSatisfy({ $0 < 60 }) else { return nil }
            let total = bits.reduce(0) { $0 * 60 + $1 }
            let word = rest.prefixMatch(of: #/\s*([a-z]+)/#)
            if let word, let u = unit(String(word.1)) {
                rest.removeSubrange(word.range)
                parts.append(Part(value: bits.count == 2 && u == 3600 ? total * 60 : total, unit: 1))
            } else {
                parts.append(Part(value: total, unit: 1))
            }
        } else if let m = rest.prefixMatch(of: #/(\d+)\/(\d+)/#) {
            rest.removeSubrange(m.range)
            guard let a = Double(m.1), let b = Double(m.2), b > 0 else { return nil }
            if let v = value, !article { value = v + a / b } else { value = a / b; isFraction = a < b }
            article = false; joined = false
        } else if let m = rest.prefixMatch(of: #/\d+(?:\.\d+)?|\.\d+/#) {
            rest.removeSubrange(m.range)
            if value != nil, !article { flush() }
            guard let v = Double(m.0.hasPrefix(".") ? "0" + m.0 : String(m.0)) else { return nil }
            value = v; article = false; fromWord = false; joined = false; isFraction = false
        } else if let m = rest.prefixMatch(of: #/[a-z]+/#) {
            rest.removeSubrange(m.range)
            var w = String(m.0)
            // "fortyfive" is forty, then five.
            if numberWords[w] == nil, let tens = numberWords.first(where: { $0.value >= 20 && w.hasPrefix($0.key) && numberWords[String(w.dropFirst($0.key.count))] != nil }) {
                rest = Substring(String(w.dropFirst(tens.key.count)) + String(rest))
                w = tens.key
            }
            if w == "and" || w == "n" { joined = true }
            else if w == "a" || w == "an" { if value == nil { value = 1; article = true } }
            else if w == "half" || w == "halves" { fraction(0.5) }
            else if w == "quarter" || w == "quarters" { fraction(0.25) }
            else if w == "hundred" { value = (value ?? 1) * 100; article = false }
            else if let n = numberWords[w] {
                if let v = value, fromWord, v >= 20, v.truncatingRemainder(dividingBy: 10) == 0, n < 10 { value = v + n }
                else if let v = value, fromWord, v >= 100 { value = v + n }
                else { if value != nil, !article { flush() }; value = n }
                fromWord = true; article = false; joined = false; isFraction = false
            } else if let n = named[w] ?? (w.hasSuffix("s") ? named[String(w.dropLast())] : nil) {
                // Two pomodoros are twice as long, but 3 eggs are not, and "20 nap" is about minutes.
                if w.hasPrefix("pomo"), let v = value { parts.append(Part(value: n * v, unit: 1)); value = nil; article = false } else { usual = n }
            } else if let u = unit(w) {
                if value == nil, u == 86_400 || w.hasSuffix("s") && w.count > 4 { return nil } // "day 3" has a number, but not of days; "office hours" has none
                parts.append(Part(value: value ?? 1, unit: u, bareUnit: value == nil))
                if value == nil, parts.count > 1 || w.count == 1 { return nil } // "min 5 sec" has no number to go with min
                value = nil; article = false; joined = false; fromWord = false; isFraction = false
            } else if !filler.contains(w) || w == "to" && (value != nil || !parts.isEmpty) { return nil } // "from 2 to 4" is not a length
        } else { return nil }
    }
    if article { value = nil } // a stray "a"
    flush()
    if parts.isEmpty, let usual { return (usual, false) }

    // "min 5 sec" has no number to go with min; "minute and a half" is fine.
    if parts.count > 1, parts[0].bareUnit, parts[0].unit! < 3600, !parts[1].isFraction { return nil }

    // Numbers with no unit take it from their neighbours.
    let bare = parts.indices.filter { parts[$0].unit == nil }
    if parts.count == 1, bare.count == 1 { parts[0].unit = 60 }
    else if parts.count == 2, bare.count == 2 { // "1 30" reads like 1:30
        guard parts[1].value < 60 else { return nil }
        parts[0].unit = 60; parts[1].unit = 1
    } else {
        for i in bare {
            if i > 0, let u = parts[i - 1].unit {
                if parts[i].isFraction { parts[i].unit = u } // an hour and a half
                else if u >= 3600 { parts[i].unit = 60 } else if u == 60 { parts[i].unit = 1 } else { return nil }
            } else if i + 1 < parts.count, let u = parts[i + 1].unit, u < 3600, u < 60 || parts[i].value <= 12 { parts[i].unit = u * 60 } // "1 20 min", but not "101 45 min"
            else { return nil }
        }
    }
    let total = parts.reduce(0) { $0 + $1.value * ($1.unit ?? 0) }.rounded()
    guard total.isFinite, total >= 1 else { return nil }
    return (total, exact: total.truncatingRemainder(dividingBy: 60) != 0)
}

// MARK: Saying it back

/// "54 min 2 sec", for showing what was understood.
func spoken(_ seconds: Double) -> String {
    let t = Int(seconds.rounded())
    let bits = [(t / 3600, "hr"), (t / 60 % 60, "min"), (t % 60, "sec")].filter { $0.0 > 0 }.map { "\($0.0) \($0.1)" }
    return bits.joined(separator: " ")
}

func spoken(_ request: Request, now: Date = Date()) -> String {
    let seconds = request.seconds
    switch request {
    case .add: return (seconds < 0 ? "take off " : "add ") + spoken(abs(seconds))
    case .open: return "Counts up until you stop"
    case .run, .until:
        let end = now.addingTimeInterval(seconds), length: Double
        if case .until = request, seconds >= 60 { length = (seconds / 60).rounded() * 60 } else { length = seconds }
        return spoken(length) + ", ends " + end.formatted(date: .omitted, time: .shortened)
            + (Calendar.current.isDate(end, inSameDayAs: now) ? "" : " tomorrow")
    }
}

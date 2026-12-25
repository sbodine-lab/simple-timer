import Foundation

let maxDuration: Double = 86_400
let standardPresets = [10, 25, 45, 60]
/// The quick times on the buttons and in the menus. Changed in Settings.
var presetMinutes = standardPresets

// MARK: Text

/// "5, 10, 25" from Settings. Up to six different whole minutes.
func parsePresets(_ text: String) -> [Int] {
    var seen: [Int] = []
    for part in text.split(whereSeparator: { !$0.isNumber }) {
        if let n = Int(part), (1...999).contains(n), !seen.contains(n) { seen.append(n) }
    }
    return Array(seen.prefix(6))
}

func clock(_ seconds: Double) -> String {
    let t = Int(max(0, seconds).rounded(.up))
    let h = t / 3600, m = t / 60 % 60, s = t % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
}

private func hoursAndMinutes(_ m: Int, minuteSuffix: String) -> String {
    if m < 60 { return "\(m)\(minuteSuffix)" }
    return m % 60 == 0 ? "\(m / 60)h" : "\(m / 60)h \(m % 60)m"
}

func shortDuration(_ seconds: Double) -> String {
    let t = Int(seconds.rounded())
    return t % 60 != 0 ? clock(seconds) : hoursAndMinutes(t / 60, minuteSuffix: "m")
}

// MARK: Model

/// The clocks a timer goes by. The checks wind their own.
struct Ticks {
    /// Seconds since boot, counting time asleep, so a timer stays right across sleep and clock changes.
    var now = { Double(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1e9 }
    /// Seconds since boot without the time asleep.
    var awake = { Double(clock_gettime_nsec_np(CLOCK_UPTIME_RAW)) / 1e9 }
    var date = { Date() }
}

/// All timer state. Knows nothing about windows; tells its owner when something changed.
final class TimerModel {
    enum Phase { case input, timer, finished }
    var ticks = Ticks()

    private(set) var total = 0.0
    private(set) var remaining = 0.0
    private(set) var running = false
    private(set) var finished = false
    private(set) var finishCount = 0
    var editing = true { didSet { if editing != oldValue { onChange() } } }
    var minutesOnly: Bool { didSet { defaults.set(minutesOnly, forKey: "minutesOnly"); onChange() } }
    private(set) var lastDuration: Double

    /// Seconds were asked for, so they are shown even when only minutes usually are.
    private var exact = false

    /// Seconds this timer has really run with you there: no pauses, no time skipped with −1,
    /// and nothing while the Mac slept or the app was closed.
    var worked: Double { workedBefore + (running ? awake - runningSince : 0) }
    private var awake: Double { ticks.awake() }
    /// When the time was up. `late` means that nobody was there for it.
    private(set) var endedAt: Date?
    var late: Bool { finished && (endedAt.map { ticks.date().timeIntervalSince($0) > 600 } ?? false) }
    /// Seconds since the time was up, also when the Mac slept through it or its clock was changed.
    var sinceEnd: Double { finished ? max(0, now - ended) : 0 }
    private var ended = 0.0, endedAwake = 0.0, slept = 0.0
    /// The time is up and that has to be seen. Not when you stopped it yourself.
    var rings: Bool { finished && !calm }

    // MARK: Counting up

    /// Counts up until you stop it: "open" from zero, or on from where the time ran out.
    private(set) var open = false
    /// It goes on after its time was up. Only what came after is shown, but all of it is worked.
    private(set) var over = false
    /// Stopped by hand while it counted up. Nothing rings or glows then.
    private(set) var calm = false
    /// What had been worked when the time was up.
    private var base = 0.0
    /// What the counting shows, in seconds.
    var passed: Double { max(0, worked - base) }
    private var noted = 0.0
    private var workedBefore = 0.0, runningSince = 0.0

    /// For the tests: as if this much had been worked already.
    func pretendWorked(_ s: Double) { workedBefore += s }

    /// Paused by Pip while you are somewhere else, not by you.
    private(set) var held = false
    func hold() { if running { stopRunning(); held = true; onChange() } }
    func unhold() { if held { togglePause() } }

    var onChange: () -> Void = {}
    var onFinish: () -> Void = {}

    private let defaults: UserDefaults
    private var endTime = 0.0
    private var timer: Timer?

    var hasTimer: Bool { total > 0 }
    var phase: Phase { finished ? .finished : (editing || !hasTimer ? .input : .timer) }
    /// How much of the bar there is, 0...1. Counting down it is what is left. Counting up it fills toward your usual time, and stays full.
    var fraction: Double { !hasTimer || finished || over ? 1 : min(1, max(0, (open ? passed : remaining) / total)) }
    /// How far along it is, 0...1. What goes up in the town rises with this.
    var risen: Double { open ? fraction : hasTimer ? 1 - remaining / total : 0 }
    var displayText: String {
        if open {
            // Whole minutes that have gone by. The first one goes by in seconds, so you see it has started.
            let t = passed.rounded(.down), few = t < 60 && !over
            if few || !minutesOnly { return (over ? "+" : "") + clock(t) }
            return (over ? "+" : "") + hoursAndMinutes(max(1, Int(t / 60)), minuteSuffix: " min")
        }
        guard (minutesOnly && !exact) || previewsMinutes, remaining > 60 else { return clock(remaining) }
        return hoursAndMinutes(Int((remaining / 60).rounded(.up)), minuteSuffix: " min")
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        lastDuration = defaults.double(forKey: "lastDuration")
        minutesOnly = defaults.object(forKey: "minutesOnly") as? Bool ?? true
    }

    /// A still picture of a running timer, for the theme previews. Never ticks and never saves.
    static func sample() -> TimerModel {
        let m = TimerModel(defaults: .standard)
        m.total = 600; m.remaining = 440; m.running = true; m.editing = false; m.previewsMinutes = true
        return m
    }
    private var previewsMinutes = false
    /// A working timer for the welcome. It counts down but is never saved.
    static func demo() -> TimerModel { let m = TimerModel(defaults: .standard); m.forShow = true; return m }
    private var forShow = false

    private var now: Double { ticks.now() }

    /// `remember` keeps this as the time that Return and "Again" start. With `open` it counts up, and the time is only how long the bar takes to fill.
    func start(_ duration: Double, remember: Bool = true, exact: Bool = false, open: Bool = false) {
        self.exact = exact
        self.open = open
        let d = min(max(duration.rounded(), 1), maxDuration)
        total = d; remaining = d
        finished = false; running = false; held = false; over = false; calm = false
        workedBefore = 0; base = 0
        if remember, !forShow, !open {
            lastDuration = d
            defaults.set(d, forKey: "lastDuration")
        }
        run()
        if editing { editing = false } else { onChange() }
    }

    /// Longer than this after the end, and going on starts from now.
    static let gap = 120.0
    /// On from the end, as one and the same stretch: counting up, or for a little longer. `here` means you worked on right through the end.
    func goOn(for seconds: Double? = nil, here: Bool = false) {
        guard finished, hasTimer else { return }
        let since = max(0, awake - endedAwake)
        // Stopped by hand and going on after all is still the same count.
        if !calm || seconds != nil { base = workedBefore; over = seconds == nil }
        if seconds == nil, !calm, here, since <= Self.gap { workedBefore += since }
        open = seconds == nil
        if let seconds { total = min(max(seconds.rounded(), 1), maxDuration); remaining = total; exact = false; base = 0 }
        finished = false; calm = false; held = false; endedAt = nil
        run()
        if editing { editing = false } else { onChange() }
    }
    /// Enough, for one that counts up. `idle` is time at the end that nobody was there for.
    func stop(idle: Double = 0) {
        guard open, !finished else { return }
        workedBefore = max(base, worked - max(0, idle))
        running = false
        finish(at: ticks.date().addingTimeInterval(-max(0, idle)), calm: true, tell: false)
    }

    func togglePause() {
        guard hasTimer, !finished else { return }
        held = false
        if running {
            stopRunning()
        } else {
            run()
        }
        onChange()
    }

    private func stopRunning() {
        if !open { remaining = max(0, endTime - now) }
        workedBefore = worked
        running = false
        timer?.invalidate(); timer = nil
        save()
    }

    func add(_ seconds: Double) {
        guard hasTimer, !finished else {
            if seconds > 0 { start(seconds) }
            return
        }
        if open { // nothing to take away from, but "+5" is five more and then it is over
            guard seconds > 0 else { return }
            workedBefore = worked; runningSince = awake
            open = false; over = false; base = 0
            total = min(seconds, maxDuration); remaining = total
            if running { run() } else { save() }
            return onChange()
        }
        let current = running ? endTime - now : remaining
        remaining = min(max(current + seconds, 1), maxDuration)
        total = max(total, remaining)
        if running { run() } else { save() }
        onChange()
    }

    func reset() {
        timer?.invalidate(); timer = nil
        total = 0; remaining = 0; running = false; finished = false; held = false; open = false; over = false; calm = false; base = 0
        save()
        if editing { onChange() } else { editing = true }
    }

    /// Call after sleep or unlock.
    func refresh() { if running { tick() } }

    private func run() {
        workedBefore = worked
        runningSince = awake
        slept = now - awake
        running = true
        endTime = now + remaining
        save()
        schedule()
    }

    /// One wake-up per second, just after the shown second changes.
    private func schedule() {
        timer?.invalidate()
        let left = open ? .infinity : max(0, endTime - now)
        var wait = open ? 1 - passed.truncatingRemainder(dividingBy: 1) : left - left.rounded(.down)
        if wait < 0.004 { wait += 1 }
        let t = Timer(timeInterval: min(left, wait) + 0.002, repeats: false) { [weak self] _ in self?.tick() }
        t.tolerance = 0.01
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func tick() {
        if open {
            // A Mac that was shut for longer than a walk to the next room: it ended when that happened.
            let asleep = now - awake - slept
            if asleep > 600 { return finish(at: ticks.date().addingTimeInterval(-asleep), calm: true) }
            slept += asleep
            if passed >= maxDuration { return finish(at: ticks.date(), calm: true) }
        } else {
            remaining = max(0, endTime - now)
            guard remaining > 0.001 else { return finish(at: ticks.date().addingTimeInterval(endTime - now)) }
        }
        // Written down now and then, so pulling the plug loses seconds at most.
        if abs(worked - noted) >= 15 { save() }
        schedule()
        onChange()
    }

    private func finish(at end: Date, calm: Bool = false, tell: Bool = true) {
        timer?.invalidate(); timer = nil
        workedBefore = worked
        // While the Mac slept nobody worked, so the two clocks may not have moved together.
        let ago = max(0, ticks.date().timeIntervalSince(end))
        ended = now - ago; endedAwake = max(awake - ago, runningSince)
        endedAt = end
        self.calm = calm
        remaining = 0; running = false; finished = true
        finishCount += 1
        save()
        editing = false
        onChange()
        if tell { onFinish() }
    }

    // MARK: Surviving a quit

    func save() {
        if forShow { return }
        noted = worked
        guard hasTimer, !finished else {
            ["saved.total", "saved.end", "saved.paused", "saved.exact", "saved.worked", "saved.at", "saved.there", "saved.open"].forEach(defaults.removeObject)
            return
        }
        defaults.set(total, forKey: "saved.total")
        defaults.set(exact, forKey: "saved.exact")
        defaults.set(worked, forKey: "saved.worked")
        defaults.set(true, forKey: "saved.there") // versions before 5.6 did not keep this up to date
        let date = ticks.date().timeIntervalSince1970
        defaults.set(date, forKey: "saved.at")
        // An earlier version finds neither an end nor a pause in it, and leaves it alone.
        if open {
            defaults.set(["base": base, "over": over, "running": running] as [String: Any], forKey: "saved.open")
            return ["saved.end", "saved.paused"].forEach(defaults.removeObject)
        }
        defaults.removeObject(forKey: "saved.open")
        if running {
            defaults.set(date + remaining, forKey: "saved.end")
            defaults.removeObject(forKey: "saved.paused")
        } else {
            defaults.set(remaining, forKey: "saved.paused")
            defaults.removeObject(forKey: "saved.end")
        }
    }

    /// True if a timer from the last run was picked up again.
    func restore() -> Bool {
        let savedTotal = defaults.double(forKey: "saved.total")
        guard savedTotal > 0 else { return false }
        exact = defaults.bool(forKey: "saved.exact")
        let date = ticks.date().timeIntervalSince1970
        if let up = defaults.dictionary(forKey: "saved.open") {
            // Nobody was working while the app was closed, so it goes on from what there was.
            open = true; total = savedTotal
            base = up["base"] as? Double ?? 0; over = up["over"] as? Bool ?? false
            workedBefore = defaults.double(forKey: "saved.worked")
            runningSince = awake
            let at = defaults.double(forKey: "saved.at")
            if up["running"] as? Bool ?? false {
                // Closed for longer than a restart takes: it ended back then.
                if date - at > 600 { finish(at: Date(timeIntervalSince1970: at), calm: true); return true }
                run()
            }
            editing = false
            onChange()
            return true
        }
        if let end = defaults.object(forKey: "saved.end") as? Double {
            let left = end - date
            // It kept running while the app was closed. Older versions did not save how long it had run.
            workedBefore = if defaults.bool(forKey: "saved.there") { defaults.double(forKey: "saved.worked") } else if let at = defaults.object(forKey: "saved.at") as? Double {
                defaults.double(forKey: "saved.worked") + max(0, min(end, date) - at)
            } else { max(0, savedTotal - max(0, left)) }
            if left > 0.5 {
                total = savedTotal; remaining = min(left, savedTotal)
                run()
            } else { // it ended meanwhile, and what was done before still counts
                total = savedTotal
                finish(at: Date(timeIntervalSince1970: end))
                return true
            }
        } else {
            let paused = defaults.double(forKey: "saved.paused")
            guard paused > 0 else { reset(); return false }
            workedBefore = defaults.object(forKey: "saved.at") == nil ? savedTotal - paused : defaults.double(forKey: "saved.worked")
            total = savedTotal; remaining = min(paused, savedTotal)
        }
        editing = false
        onChange()
        return true
    }
}

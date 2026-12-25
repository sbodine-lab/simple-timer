import AVFoundation

/// Few and soft, like a felt pad on wood. You hear what you do, and nothing the app does by itself except what is worth hearing:
/// something finished, a day complete, Pip taking hold. Sleigh bells are only for whoever clicks the sleigh.
enum Sfx: Int, CaseIterable {
    case start, pause, tap, up, down, land, reject, pip
    case done, day, jingle
    static let moments: Set<Sfx> = [.done, .day, .jingle]
}

/// What plays when time is up. This is the only real sound in the app.
enum Alarm: String, CaseIterable {
    case chime, marimba, bowl, harp, jingle
    var title: String { rawValue.capitalized }
}

/// Clicks and alarms, all made in code. They are built and played on their own queue,
/// so the timer never waits for the speakers.
final class SoundBoard {
    /// One tap of wood on wood. `pitch` is the lowest of its three modes, and `soft` how padded the thing that hits it is.
    private struct Tap {
        var at = 0.0
        let gain: Double, pitch: Double
        var soft = 0.5
    }
    /// The modes of a plain bar, which are not in tune with each other. That keeps a tap from sounding like a note.
    private static let modes = [(1.0, 1.0), (2.76, 0.42), (5.4, 0.12)]
    /// Wood swallows its own sound at a rate that goes with the pitch. This one number is what makes it wood and not metal or glass.
    private static let damping = 0.088

    /// Things that undo each other are the same two taps the other way round, with the weight on the last one.
    private static let recipes: [Sfx: [Tap]] = [
        .start: [Tap(gain: 0.36, pitch: 430, soft: 0.8), Tap(at: 0.05, gain: 0.95, pitch: 640, soft: 0.8)], // tock, tick: off it goes
        .pause: [Tap(gain: 0.42, pitch: 640, soft: 0.8), Tap(at: 0.05, gain: 0.9, pitch: 430, soft: 0.8)],  // tick, tock: and it rests
        .tap: [Tap(gain: 0.6, pitch: 560, soft: 0.8)],
        .up: [Tap(gain: 0.34, pitch: 760, soft: 0.7)],                                      // winding it up
        .down: [Tap(gain: 0.34, pitch: 640, soft: 0.7)],                                    // and back
        .land: [Tap(gain: 0.95, pitch: 300, soft: 0.9), Tap(at: 0.07, gain: 0.28, pitch: 330, soft: 0.9)], // set down, with its small bounce
        .reject: [Tap(gain: 0.6, pitch: 330, soft: 0.9), Tap(at: 0.085, gain: 0.55, pitch: 310, soft: 0.9)],
        .pip: [Tap(gain: 0.6, pitch: 520, soft: 0.8), Tap(at: 0.09, gain: 0.7, pitch: 700, soft: 0.8)],
    ]
    /// The same sound twice in a row is what gets tiring, and real things never make it. The busy ones get the most takes.
    static func takes(_ sfx: Sfx) -> Int { [.tap, .up, .down].contains(sfx) ? 10 : [.start, .pause, .pip].contains(sfx) ? 6 : 4 }

    private let queue = DispatchQueue(label: "sounds", qos: .userInteractive)
    private var clicks: [Sfx: [AVAudioPlayer]] = [:]
    private var last: [Sfx: Int] = [:]
    private var lastNotch = DispatchTime(uptimeNanoseconds: 0)
    private var ringer: (Alarm, AVAudioPlayer)?
    private let defaults: UserDefaults

    /// Only the clicks. The alarm has its own setting.
    var clicksOn: Bool { didSet { defaults.set(clicksOn, forKey: "clickSounds") } }
    /// `nil` is a silent finish.
    var alarm: Alarm? {
        didSet {
            defaults.set(alarm != nil, forKey: "sound")
            if let alarm { defaults.set(alarm.rawValue, forKey: "alarm") }
            loadAlarm()
        }
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        clicksOn = defaults.object(forKey: "clickSounds") as? Bool ?? true
        let on = defaults.object(forKey: "sound") as? Bool ?? true
        alarm = on ? Alarm(rawValue: defaults.string(forKey: "alarm") ?? "") ?? .chime : nil
        queue.async { [self] in
            for sfx in Sfx.allCases {
                clicks[sfx] = (0..<Self.takes(sfx)).compactMap { Self.player(Self.samples(sfx, take: $0)) }
            }
        }
        loadAlarm()
    }

    func play(_ sfx: Sfx, after delay: Double = 0) {
        guard clicksOn else { return }
        queue.asyncAfter(deadline: .now() + delay) { [self] in
            if sfx == .up || sfx == .down { // a fast scroll purrs instead of buzzing
                let now = DispatchTime.now()
                guard now.uptimeNanoseconds - lastNotch.uptimeNanoseconds > 28_000_000 else { return }
                lastNotch = now
            }
            guard let takes = clicks[sfx], !takes.isEmpty else { return }
            // Any take but the last one.
            var n = Int.random(in: 0..<takes.count)
            if n == last[sfx] { n = (n + 1) % takes.count }
            last[sfx] = n
            restart(takes[n])
        }
    }

    /// How often the alarm was asked for, for the checks.
    private(set) var rang = 0
    /// Asked for, and not yet stopped.
    private(set) var ringing = false
    func playAlarm() { rang += 1; ringing = true; queue.async { [self] in if let ringer { restart(ringer.1) } } }
    func stopAlarm() { ringing = false; queue.async { [self] in ringer?.1.stop() } }

    /// Called on the queue's behalf: builds the chosen alarm, silencing the one before it.
    private func loadAlarm() {
        let wanted = alarm
        queue.async { [self] in
            guard ringer?.0 != wanted else { return }
            ringer?.1.stop()
            ringer = wanted.flatMap { a in Self.player(Self.samples(a)).map { (a, $0) } }
        }
    }

    /// The tests turn this down and count what would have been heard.
    var volume: Float = 1
    private var started = 0
    var count: Int { queue.sync { started } }

    private func restart(_ p: AVAudioPlayer) {
        p.volume = volume
        p.currentTime = 0
        if p.play() { started += 1 }
    }

    private static func player(_ samples: [Double]) -> AVAudioPlayer? {
        let p = try? AVAudioPlayer(data: wav(samples))
        p?.prepareToPlay()
        return p
    }

    // MARK: Clicks

    static let rate = 44_100.0

    static func samples(_ sfx: Sfx, take: Int = 0) -> [Double] {
        guard let taps = recipes[sfx] else { return moment(sfx, take) }
        var seed: UInt32 = 0x9E37_79B9 &+ UInt32(take) &* 7919 &+ UInt32(sfx.rawValue) &* 104_729
        func random() -> Double { // -1 to 1
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return Double(seed >> 8) / 8_388_608 - 1
        }
        for _ in 0..<4 { _ = random() }
        var out = [Double](repeating: 0, count: Int((taps.map(\.at).max()! + 0.06) * rate))
        for (n, tap) in taps.enumerated() {
            // No two takes are hit in quite the same place, at the same moment or equally hard.
            let pitch = tap.pitch * (1 + 0.025 * random()), gain = tap.gain * (1 + 0.12 * random())
            let start = tap.at + (n > 0 ? 0.002 * random() : 0), place = (0..<modes.count).map { _ in 1 + 0.25 * random() }
            let rise = 0.0006 + 0.002 * tap.soft // a rounded beginning, still too fast to feel late
            var a = 0.0, b = 0.0
            for i in Int((start * rate).rounded(.up))..<out.count {
                let t = Double(i) / rate - start
                let hiss = random(), cut = 0.62 - 0.36 * tap.soft
                a += cut * (hiss - a); b += cut * (a - b) // the contact, with everything sharp taken off
                var body = 0.0
                for (k, (ratio, level)) in modes.enumerated() {
                    let f = pitch * ratio
                    body += level * place[k] * (1 - 0.5 * tap.soft * Double(min(k, 1))) * sin(2 * .pi * f * t) * exp(-t * .pi * f * damping)
                }
                let edge = t < rise ? 0.5 - 0.5 * cos(.pi * t / rise) : 1
                out[i] += gain * edge * (body * 0.75 + 0.8 * b * exp(-t / 0.0016))
            }
        }
        // The noise differs in every take, so the loudness is set last: a little up or down, never a jump.
        let loudest = taps.map(\.gain).max()! * 0.13 * (1 + 0.12 * random()), peak = out.map(abs).max()!
        return faded(out.map { $0 * loudest / peak }, over: 0.01)
    }

    // MARK: Moments

    /// Low, round notes, like a piano with the soft pedal down. Quiet, and over within a second.
    private static func moment(_ sfx: Sfx, _ take: Int) -> [Double] {
        var seed = UInt32(take &+ 1) &* 2_654_435_761 &+ UInt32(sfx.rawValue)
        func random() -> Double { seed = seed &* 1_664_525 &+ 1_013_904_223; return Double(seed >> 8) / 8_388_608 - 1 }
        for _ in 0..<4 { _ = random() }
        let felt = [(1.0, 1.0, 0.24), (2.0, 0.12, 0.12), (3.0, 0.03, 0.06)]
        func play(_ notes: [(Double, Double, Double)], _ partials: [(Double, Double, Double)], _ length: Double, _ level: Double) -> [Double] {
            let made = notes.map { n in (n.0 * (1 + 0.0015 * random()), n.1 + 0.004 * abs(random()), n.2 * (1 + 0.1 * random())) }
            return faded((0..<Int(length * rate)).map { i in
                let now = Double(i) / rate
                return level * made.reduce(0) { sum, n in
                    let t = now - n.1
                    return t < 0 ? sum : sum + n.2 * min(t / 0.014, 1) * partials.reduce(0) { $0 + $1.1 * sin(2 * .pi * n.0 * $1.0 * t) * exp(-t / $1.2) }
                }
            }, over: 0.08)
        }
        switch sfx {
        case .done: return play([(392, 0, 0.8), (587.33, 0.12, 1)], felt, 0.8, 0.07)
        case .day: return play([(392, 0, 0.75), (493.88, 0.09, 0.8), (587.33, 0.18, 0.85), (783.99, 0.28, 0.9)], felt, 1, 0.06)
        default:
            let shakes = [0, 0.13, 0.26, 0.45].map { (at: $0 + 0.006 * abs(random()), gain: 1 + 0.15 * random()) }
            return faded((0..<Int(0.75 * rate)).map { i in 0.032 * shakes.reduce(0) { $0 + $1.gain * bells(Double(i) / rate - $1.at) } }, over: 0.05)
        }
    }
    /// One shake of a strap of sleigh bells: many small bells, none quite in tune.
    private static func bells(_ t: Double) -> Double {
        guard t >= 0, t < 0.4 else { return 0 }
        return [(3130.0, 0.05), (3710, 0.045), (4390, 0.05), (5230, 0.035), (6170, 0.03), (7450, 0.02)].reduce(0) { $0 + sin(2 * .pi * $1.0 * t) * exp(-t / $1.1) } * min(t / 0.002, 1) * 0.5
    }

    // MARK: Alarms

    static func samples(_ alarm: Alarm) -> [Double] {
        /// One struck note: partials as (ratio, loudness, fade in seconds).
        func note(_ f: Double, at start: Double, _ partials: [(Double, Double, Double)], attack: Double = 0.003) -> (Double) -> Double {
            { now in
                let t = now - start
                guard t >= 0 else { return 0 }
                return min(t / attack, 1) * partials.reduce(0) { $0 + $1.1 * sin(2 * .pi * f * $1.0 * t) * exp(-t / $1.2) }
            }
        }
        // Said once, softly, and all of them about equally loud: a tap on the shoulder. It comes once more if nobody answers.
        let length: Double, notes: [(Double) -> Double], level: Double
        switch alarm {
        case .chime: // two notes going up, low and round
            let bell = [(1.0, 1.0, 0.42), (2, 0.08, 0.22)]
            (length, level) = (1.9, 0.115)
            notes = [note(523.25, at: 0, bell, attack: 0.022), note(783.99, at: 0.26, bell, attack: 0.022)]
        case .marimba:
            let bar = [(1.0, 1.0, 0.26), (3.93, 0.16, 0.05)]
            (length, level) = (1.4, 0.12)
            notes = [392, 493.88, 587.33, 783.99].enumerated().map { note($1, at: Double($0) * 0.16, bar, attack: 0.01) }
        case .bowl:
            (length, level) = (2.6, 0.13)
            notes = [note(329.63, at: 0, [(1, 1, 0.8), (1.004, 0.7, 0.8), (2.71, 0.3, 0.45), (5.2, 0.03, 0.2)], attack: 0.05)]
        case .harp: // a slow hand across the strings
            let string = [(1.0, 1.0, 0.42), (2.0, 0.22, 0.24), (3.0, 0.07, 0.12)]
            (length, level) = (2, 0.085)
            notes = [293.66, 392, 440, 587.33, 783.99].enumerated().map { note($1, at: Double($0) * 0.1, string, attack: 0.008) }
        case .jingle: // the last line of the old song, on a music box, with one shake of the bells
            let beat = 0.23, box = [(1.0, 1.0, 0.34), (2.0, 0.14, 0.2), (3.0, 0.04, 0.1)]
            let song: [(Double, Double)] = [(0, 659.25), (1, 783.99), (2, 523.25), (3.5, 587.33), (4, 659.25)]
            (length, level) = (4 * beat + 1.1, 0.12)
            notes = song.map { note($0.1, at: $0.0 * beat, box, attack: 0.008) } + [{ 0.12 * bells($0) }]
        }
        return faded((0..<Int(length * rate)).map { i in level * notes.reduce(0) { $0 + $1(Double(i) / rate) } }, over: 0.12)
    }

    /// Ends at exactly nothing, so a sound never stops with a pop.
    private static func faded(_ samples: [Double], over seconds: Double) -> [Double] {
        let n = Double(samples.count), tail = seconds * rate
        return samples.enumerated().map { $1 * min(1, (n - 1 - Double($0)) / tail) }
    }

    static func wav(_ samples: [Double]) -> Data {
        var d = Data()
        func put<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        let bytes = UInt32(samples.count * 2)
        d.append(contentsOf: Array("RIFF".utf8)); put(36 + bytes)
        d.append(contentsOf: Array("WAVEfmt ".utf8)); put(UInt32(16))
        put(UInt16(1)); put(UInt16(1)); put(UInt32(rate)); put(UInt32(rate) * 2); put(UInt16(2)); put(UInt16(16))
        d.append(contentsOf: Array("data".utf8)); put(bytes)
        for s in samples { put(Int16(max(-1, min(1, s)) * 32_767)) }
        return d
    }
}

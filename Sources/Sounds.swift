import AVFoundation

/// Every click is a small piece of one wooden clock: its tick, its tock, and the teeth of its winder.
/// Short, dry and soft. Only the moments that matter have a few notes: something finished, a day complete, a present, Pip or a rocket flying off, and sleigh bells.
enum Sfx: Int, CaseIterable {
    case start, pause, tap, up, down, release, stop, show, hide, snap, land, reject, pip
    case done, day, gift, whoosh, jingle
    static let moments: Set<Sfx> = [.done, .day, .gift, .whoosh, .jingle]
}

/// What plays when time is up. This is the only real sound in the app.
enum Alarm: String, CaseIterable {
    case chime, marimba, bowl, bell, beep, jingle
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
        .start: [Tap(gain: 0.36, pitch: 640), Tap(at: 0.05, gain: 0.95, pitch: 980)],      // tock, tick: off it goes
        .pause: [Tap(gain: 0.42, pitch: 980), Tap(at: 0.05, gain: 0.9, pitch: 640)],       // tick, tock: and it rests
        .tap: [Tap(gain: 0.6, pitch: 860)],
        .up: [Tap(gain: 0.3, pitch: 1320, soft: 0.35)],                                    // winding it up
        .down: [Tap(gain: 0.32, pitch: 1060, soft: 0.35)],                                 // and back
        .release: [Tap(gain: 0.2, pitch: 1150, soft: 0.6)],
        .stop: [Tap(gain: 1, pitch: 460, soft: 0.6)],
        .show: [Tap(gain: 0.24, pitch: 760), Tap(at: 0.028, gain: 0.52, pitch: 1060)],
        .hide: [Tap(gain: 0.3, pitch: 1060), Tap(at: 0.028, gain: 0.5, pitch: 760)],
        .snap: [Tap(gain: 0.6, pitch: 720, soft: 0.35)],
        .land: [Tap(gain: 1, pitch: 330, soft: 0.7), Tap(at: 0.07, gain: 0.3, pitch: 370, soft: 0.7)], // a block set down, with its small bounce
        .reject: [Tap(gain: 0.6, pitch: 400, soft: 0.8), Tap(at: 0.085, gain: 0.6, pitch: 380, soft: 0.8)],
        .pip: [Tap(gain: 0.6, pitch: 940, soft: 0.6), Tap(at: 0.37, gain: 0.75, pitch: 620, soft: 0.7)], // a tick going up, a tock coming down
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
    /// In season the jingle rings instead of the usual alarm, until you pick another one.
    var festive = false {
        didSet {
            if !festive { defaults.removeObject(forKey: "noJingle") }
            if festive != oldValue { loadAlarm() }
        }
    }
    var ringing: Alarm? { alarm == nil ? nil : festive && !defaults.bool(forKey: "noJingle") ? .jingle : alarm }
    /// Chosen in Settings. The jingle picked at Christmas leaves with it, and the one from before comes back.
    func pick(_ a: Alarm?) {
        if festive { defaults.set(a != .jingle, forKey: "noJingle") }
        if festive, a == .jingle { if alarm == nil { alarm = .chime } else { loadAlarm() } } else { alarm = a }
    }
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

    func playAlarm() { queue.async { [self] in if let ringer { restart(ringer.1) } } }
    func stopAlarm() { queue.async { [self] in ringer?.1.stop() } }

    /// Called on the queue's behalf: builds the chosen alarm, silencing the one before it.
    private func loadAlarm() {
        let wanted = ringing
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
            let rise = 0.0004 + 0.001 * tap.soft // a rounded beginning, still too fast to feel late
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
                out[i] += gain * edge * (body * 0.75 + 1.5 * b * exp(-t / 0.0016))
            }
        }
        // The noise differs in every take, so the loudness is set last: a little up or down, never a jump.
        let loudest = taps.map(\.gain).max()! * 0.23 * (1 + 0.12 * random()), peak = out.map(abs).max()!
        return faded(out.map { $0 * loudest / peak }, over: 0.01)
    }

    // MARK: Moments

    /// Small notes on the same wooden bars and a few little bells. Quiet, and over within a second.
    private static func moment(_ sfx: Sfx, _ take: Int) -> [Double] {
        var seed = UInt32(take &+ 1) &* 2_654_435_761 &+ UInt32(sfx.rawValue)
        func random() -> Double { seed = seed &* 1_664_525 &+ 1_013_904_223; return Double(seed >> 8) / 8_388_608 - 1 }
        for _ in 0..<4 { _ = random() }
        let bar = [(1.0, 1.0, 0.20), (3.93, 0.22, 0.05), (9.2, 0.04, 0.015)], glass = [(1.0, 1.0, 0.24), (2.76, 0.22, 0.09), (5.4, 0.07, 0.03)]
        func play(_ notes: [(Double, Double, Double)], _ partials: [(Double, Double, Double)], _ length: Double, _ level: Double) -> [Double] {
            let made = notes.map { n in (n.0 * (1 + 0.0015 * random()), n.1 + 0.004 * abs(random()), n.2 * (1 + 0.1 * random())) }
            return faded((0..<Int(length * rate)).map { i in
                let now = Double(i) / rate
                return level * made.reduce(0) { sum, n in
                    let t = now - n.1
                    return t < 0 ? sum : sum + n.2 * min(t / 0.003, 1) * partials.reduce(0) { $0 + $1.1 * sin(2 * .pi * n.0 * $1.0 * t) * exp(-t / $1.2) }
                }
            }, over: 0.08)
        }
        switch sfx {
        case .done: return play([(783.99, 0, 0.8), (1046.5, 0.11, 1)], bar, 0.6, 0.1)
        case .day: return play([(523.25, 0, 0.8), (659.25, 0.1, 0.8), (783.99, 0.2, 0.85), (1046.5, 0.32, 1), (659.25, 0.32, 0.45)], bar, 1, 0.1)
        case .gift: return play([(1046.5, 0, 0.7), (1318.5, 0.065, 0.75), (1568, 0.13, 0.8), (2093, 0.2, 0.9)], glass, 0.85, 0.06)
        case .jingle:
            let shakes = [0, 0.13, 0.26, 0.45].map { (at: $0 + 0.006 * abs(random()), gain: 1 + 0.15 * random()) }
            return faded((0..<Int(0.75 * rate)).map { i in 0.045 * shakes.reduce(0) { $0 + $1.gain * bells(Double(i) / rate - $1.at) } }, over: 0.05)
        default: // air rushing past, rising and gone
            var low = 0.0, band = 0.0
            let bend = 1 + 0.08 * random()
            return faded((0..<Int(0.5 * rate)).map { i in
                let t = Double(i) / rate / 0.5, f = 2 * sin(.pi * (350 + 1500 * t) * bend / rate)
                low += f * band; band += f * (random() - low - 0.9 * band)
                return 0.085 * pow(sin(.pi * pow(t, 0.7)), 2) * band
            }, over: 0.05)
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
        var length: Double, notes: [(Double) -> Double], level: Double
        switch alarm {
        case .chime: // the one the timer has always had
            let bell = [(1.0, 1.0, 1 / 4.2), (2, 0.12, 1 / 4.2)]
            (length, level) = (1.4, 0.22)
            notes = [note(880, at: 0, bell, attack: 0.006), note(1318.5, at: 0.18, bell, attack: 0.006)]
        case .marimba:
            let bar = [(1.0, 1.0, 0.26), (3.93, 0.28, 0.06), (9.2, 0.07, 0.02)]
            (length, level) = (2.3, 0.2)
            notes = [0, 1.0].flatMap { again in
                [523.25, 659.25, 783.99, 1046.5].enumerated().map { note($1, at: again + Double($0) * 0.13, bar) }
            }
        case .bowl:
            (length, level) = (4, 0.24)
            notes = [note(392, at: 0, [(1, 1, 1.3), (1.004, 0.7, 1.3), (2.71, 0.5, 0.8), (5.2, 0.16, 0.35)], attack: 0.012)]
        case .bell: // a kitchen timer
            (length, level) = (2.2, 0.1)
            let brass = [(1.0, 0.8, 0.22), (2.02, 0.6, 0.16), (2.74, 0.35, 0.1), (4.1, 0.15, 0.05)]
            notes = [0, 0.95].flatMap { again in (0..<11).map { note(1180, at: again + Double($0) * 0.052, brass, attack: 0.001) } }
        case .jingle: // the old song, on small bells over sleigh bells
            let beat = 0.245, bell = [(1.0, 1.0, 0.42), (2.0, 0.22, 0.3), (3.0, 0.10, 0.16), (5.4, 0.05, 0.05)]
            let song: [(Double, Double)] = [(0, 659.25), (1, 659.25), (2, 659.25), (4, 659.25), (5, 659.25), (6, 659.25), (8, 659.25), (9, 783.99), (10, 523.25), (11.5, 587.33), (12, 659.25)]
            (length, level) = (12 * beat + 1.5, 0.22)
            notes = song.map { note($0.1 * 2, at: $0.0 * beat, bell) } + (0...12).map { b in { now in 0.16 * bells(now - Double(b) * beat) } }
        case .beep:
            (length, level) = (1.9, 0.24)
            notes = [0, 0.13, 0.26, 0.95, 1.08, 1.21].map { start in
                { now in
                    let t = now - start
                    guard t >= 0, t < 0.085 else { return 0 }
                    return min(t / 0.006, (0.085 - t) / 0.02, 1) * (sin(2 * .pi * 1568 * t) + 0.12 * sin(2 * .pi * 4704 * t))
                }
            }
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

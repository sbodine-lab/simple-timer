import AppKit

/// How a ball of each kind moves. Small differences, felt more than seen.
struct Nature: Equatable {
    /// How high he hops, and how many small bounces come after it.
    var hop: CGFloat = 1, bounces = 0
    /// How much he gives when he lands or is pressed, and how long he hangs in the air.
    var soft: CGFloat = 1, float = 1.0
    /// How slowly he rocks back up, and how long once round takes.
    var weight = 1.0, lap = 1.0

    static func of(_ wearing: [String]) -> Nature {
        switch wearing.first(where: { Gift.of($0)?.spot == .skin }) {
        case "tennis": Nature(hop: 1.35, bounces: 2, soft: 1.1, weight: 0.8, lap: 0.92)
        case "basket": Nature(hop: 1.25, bounces: 2, soft: 0.85, lap: 0.96)
        case "beach": Nature(hop: 1.2, bounces: 1, soft: 0.8, float: 1.4, weight: 0.7, lap: 1.12)
        case "yarn": Nature(hop: 0.8, soft: 1.7, weight: 0.85)
        case "melon": Nature(hop: 0.6, soft: 0.5, weight: 1.5, lap: 1.1)
        case "marble": Nature(hop: 0.45, bounces: 1, soft: 0.12, weight: 1.35, lap: 0.92)
        case "eight": Nature(hop: 0.42, soft: 0.15, weight: 1.7, lap: 1.06)
        case "earth": Nature(hop: 0.7, soft: 0.9, float: 1.2, weight: 1.9, lap: 1.15)
        case "gold": Nature(hop: 0.62, soft: 0.4, weight: 1.6, lap: 1.06)
        case "disco": Nature(hop: 0.75, soft: 0.3, weight: 1.25, lap: 1.06)
        case "galaxy": Nature(hop: 1.1, soft: 1.2, float: 1.55, weight: 0.8, lap: 1.18)
        default: Nature()
        }
    }
}

/// How what stands next to him takes part.
enum Friend {
    case hops, floats, stands
    static func of(_ wearing: [String]) -> Friend {
        if wearing.contains("balloon") { return .floats }
        return ["duck", "cat", "robot", "snail"].contains(where: wearing.contains) ? .hops : .stands
    }
}

/// One moment of a move. Lengths are parts of Pip's width, turns go clockwise.
struct Pose: Equatable {
    var x: CGFloat = 0, up: CGFloat = 0, turn: CGFloat = 0, wide: CGFloat = 1, tall: CGFloat = 1
    /// Turned about an upright axis, like a top: his eyes go round the side.
    var spin: CGFloat = 0
    var eyes = CGPoint.zero, wink = false
    /// Where his hat has got to, and how far it has turned over.
    var hat = CGPoint.zero, flip: CGFloat = 0
    /// How high his friend is.
    var with: CGFloat = 0
}

/// A move from start to end. It always starts and ends with Pip standing still.
struct Motion {
    let seconds: Double
    let at: (Double) -> Pose
    init(_ seconds: Double, _ at: @escaping (Double) -> Pose) {
        self.seconds = seconds
        self.at = { t in t <= 0 || t >= seconds - 1e-6 ? Pose() : at(t) }
    }
    /// The same in less time, if it would take longer than this.
    func within(_ most: Double) -> Motion {
        guard seconds > most else { return self }
        let k = seconds / most, at = at
        return Motion(most) { at($0 * k) }
    }
}

/// How the end of a session looks: once round for a goal or a whole day, something small for any other.
enum Finish: Equatable { case hop, lap, small(Move) }

/// Sixteen small ways to finish. All of them come round before one is seen again.
enum Move: String, CaseIterable {
    case double, puff, roll, toss, nod, dribble, peek, sway, top, stretch, skip, wink, leap, pirouette, bow, shake

    /// Whether he has a hat on that comes off.
    static func loose(_ wearing: [String]) -> Bool {
        let fixed: Set = ["helmet", "sweatband", "apple", "sprout", "halo", "headphones", "earmuffs", "aviator", "pencil"]
        return wearing.contains { Gift.of($0)?.spot == .head && !fixed.contains($0) }
    }

    func motion(_ n: Nature, hat: Bool = false) -> Motion {
        let r = PipView.dot / 2, high = min(1.2, 0.55 + 0.45 * n.hop), give = 0.5 + 0.5 * n.soft
        let m: Motion
        switch self {
        case .double: // a small one, and a proper one
            m = Self.bouncing([0.08, 0.155].map { $0 * high }, n) { p, _ in p.with = p.up * 0.55 }
        case .dribble: // a bounce that gets smaller by itself
            m = Self.bouncing((n.float > 1.1 || n.hop > 1.2 ? [0.14, 0.06, 0.02] : [0.16, 0.085, 0.04, 0.016]).map { $0 * high }, n)
        case .leap: // one long crouch, and up he goes
            m = Self.bouncing([0.19 * high], n, crouch: 0.3, deep: 1.2) { p, k in
                p.eyes.y = k < 0.36 ? -0.02 * CGFloat(ease(k / 0.2)) : 0.03 * CGFloat(bump(k, 0.36, 0.9)); p.with = 0.05 * CGFloat(bump(k, 0.72, 0.95))
            }
        case .skip: // to the side, and back where he belongs
            let up = 0.085 * high, one = Self.bouncing([up, up], n)
            m = Motion(one.seconds) { t in
                var p = one.at(t)
                let k = t / one.seconds, go = ease(ramp(k, 0.12, 0.46)) - ease(ramp(k, 0.54, 0.88))
                p.x = 0.13 * CGFloat(go); p.turn = 0.14 * CGFloat(sin(k * 2 * .pi)) * CGFloat(bump(k, 0.02, 0.98)); p.eyes.x = 0.03 * CGFloat(sin(k * 2 * .pi))
                return p
            }
        case .toss where hat: // up goes the hat, and he is there when it comes down
            m = Motion(1.15) { t in
                let k = t / 1.15, air = ramp(k, 0.17, 0.72), up = CGFloat(4 * air * (1 - air))
                var p = Pose()
                p.squash(-0.07 * CGFloat(bump(k, 0, 0.2)) * give); p.squash(0.05 * CGFloat(bump(k, 0.14, 0.34)) * give); p.squash(-0.08 * CGFloat(bump(k, 0.70, 0.88)) * give); p.squash(0.025 * CGFloat(bump(k, 0.86, 1)) * give)
                p.up = 0.03 * CGFloat(bump(k, 0.16, 0.34))
                p.hat = CGPoint(x: 0.02 * sin(air * 2 * .pi), y: 0.25 * up); p.flip = CGFloat(ease(air)) * 2 * .pi
                if air >= 1 { p.flip = 0 }
                p.eyes.y = 0.035 * CGFloat(plateau(k, 0.12, 0.26, 0.60, 0.80))
                p.with = 0.03 * CGFloat(bump(k, 0.72, 0.92))
                return p
            }
        case .toss: // nothing to toss, so he follows one that isn't there
            m = Self.bouncing([0.11 * high, 0.05 * high], n) { p, k in p.eyes.y = 0.035 * CGFloat(plateau(k, 0.05, 0.2, 0.5, 0.8)); p.turn = 0.10 * CGFloat(sin(k * 2 * .pi)) * CGFloat(bump(k, 0, 1)) }
        case .roll: // a slow proud roll, and back
            m = Motion(1.25) { t in
                let k = t / 1.25, far = 0.165 * CGFloat(plateau(k, 0.10, 0.48, 0.56, 0.94)) - 0.022 * CGFloat(bump(k, 0, 0.2)) - 0.014 * CGFloat(bump(k, 0.88, 1))
                return Pose(x: far, turn: far / r, eyes: CGPoint(x: 0.02 * plateau(k, 0.05, 0.3, 0.45, 0.6), y: 0))
            }
        case .sway: // side to side, as if there were music
            m = Motion(1.25) { t in
                let k = t / 1.25, tip = 0.24 * CGFloat(sin(k * 2 * .pi * 2) * plateau(k, 0, 0.18, 0.72, 1))
                var p = Pose(x: tip * r, up: 0.018 * CGFloat(abs(sin(k * 2 * .pi * 2)) * bump(k, 0, 1)), turn: tip)
                p.with = 0.05 * CGFloat(abs(sin(k * 2 * .pi * 2)) * bump(k, 0.1, 1))
                return p
            }
        case .top: // round and round, and a little dizzy
            m = Motion(1.25) { t in
                let k = t / 1.25, go = ramp(k, 0.10, 0.74)
                var p = Pose()
                p.spin = -0.25 * CGFloat(bump(k, 0, 0.2)) + CGFloat(smooth(go)) * 4 * .pi
                p.squash(0.045 * CGFloat(plateau(k, 0.08, 0.3, 0.5, 0.76)) * give)
                p.turn = 0.09 * CGFloat(sin((k - 0.70) * 2 * .pi * 5.2) * plateau(k, 0.70, 0.76, 0.78, 1)); p.x = p.turn * r
                return p
            }
        case .pirouette: // once round in the air, with company
            let one = Self.bouncing([0.15 * high], n, crouch: 0.2)
            m = Motion(one.seconds) { t in
                var p = one.at(t)
                let k = t / one.seconds
                p.spin = -0.3 * CGFloat(bump(k, 0, 0.3)) + CGFloat(smooth(ramp(k, 0.2, 0.86))) * 2 * .pi
                p.with = 0.09 * CGFloat(arc(k, 0.34, 0.72))
                return p
            }
        case .peek: // round the one side, and round the other
            m = Motion(1.28) { t in
                let k = t / 1.28, side = CGFloat(plateau(k, 0.02, 0.2, 0.34, 0.5) - plateau(k, 0.42, 0.6, 0.76, 0.96))
                return Pose(x: 0.25 * side * r, turn: 0.25 * side, tall: 1 + 0.012 * abs(side), eyes: CGPoint(x: 0.045 * side, y: 0.008 * abs(side)))
            }
        case .stretch: // as tall as he gets, and a comfortable sigh
            m = Motion(1.25) { t in
                let k = t / 1.25
                var p = Pose()
                p.squash(-0.05 * CGFloat(bump(k, 0, 0.24)) * give); p.squash(0.105 * CGFloat(plateau(k, 0.14, 0.38, 0.55, 0.74)) * give); p.squash(-0.055 * CGFloat(bump(k, 0.66, 0.98)) * give)
                p.eyes.y = 0.02 * CGFloat(plateau(k, 0.14, 0.38, 0.55, 0.74))
                p.turn = 0.035 * CGFloat(sin(k * 2 * .pi * 3) * plateau(k, 0.25, 0.38, 0.5, 0.6))
                return p
            }
        case .puff: // proud, and he lets it out bit by bit
            m = Motion(1.15) { t in
                let k = t / 1.15, big = 0.085 * CGFloat(plateau(k, 0.08, 0.32, 0.5, 0.96)) * min(1.1, give) + 0.006 * CGFloat(sin(k * 2 * .pi * 9) * bump(k, 0.5, 0.96))
                var p = Pose(wide: 1 + big, tall: 1 + big)
                p.squash(-0.045 * CGFloat(bump(k, 0, 0.16)) * give)
                p.eyes.y = 0.012 * CGFloat(plateau(k, 0.1, 0.3, 0.5, 0.8))
                return p
            }
        case .bow: // thank you, thank you
            m = Motion(1.15) { t in
                let k = t / 1.15, down = CGFloat(plateau(k, 0.08, 0.34, 0.52, 0.80))
                var p = Pose()
                p.squash(0.03 * CGFloat(bump(k, 0, 0.18)) * give); p.squash(-0.075 * down * give); p.squash(0.035 * CGFloat(bump(k, 0.74, 1)) * give)
                p.eyes.y = -0.075 * down; p.hat = CGPoint(x: 0, y: -0.022 * down); p.with = 0.03 * CGFloat(bump(k, 0.4, 0.6))
                return p
            }
        case .nod: // yes. Yes.
            m = Motion(0.95) { t in
                let k = t / 0.95, down = CGFloat(bump(k, 0.02, 0.42) + 0.8 * bump(k, 0.46, 0.86))
                var p = Pose()
                p.squash(-0.038 * down * give); p.squash(0.018 * CGFloat(bump(k, 0.84, 1)))
                p.eyes.y = -0.05 * down; p.hat.y = -0.012 * down
                return p
            }
        case .wink: // just between you and him
            m = Motion(1.05) { t in
                let k = t / 1.05, lean = CGFloat(plateau(k, 0.04, 0.26, 0.62, 0.92))
                return Pose(x: 0.17 * lean * r, turn: 0.17 * lean, wink: k > 0.24 && k < 0.66)
            }
        case .shake: // off it goes, like a wet dog
            m = Motion(0.95) { t in
                let k = t / 0.95, s = sin(k * 2 * .pi * 5), much = plateau(k, 0.04, 0.22, 0.42, 0.98)
                return Pose(x: 0.012 * CGFloat(s * much), turn: 0.115 * CGFloat(s * much), eyes: CGPoint(x: -0.022 * s * much, y: 0), flip: -0.05 * CGFloat(s * much))
            }
        }
        return m.within(1.28)
    }

    /// Hop after hop, each as high as it says, with a crouch before the first and a soft landing after each.
    static func bouncing(_ ups: [CGFloat], _ n: Nature, crouch: Double = 0.09, deep: CGFloat = 1, _ more: @escaping (inout Pose, Double) -> Void = { _, _ in }) -> Motion {
        var hops: [(from: Double, to: Double, up: CGFloat)] = [], t = crouch
        for up in ups { // as long in the air as something falling that far
            let air = 0.285 * Double(up / 0.12).squareRoot() * n.float
            hops.append((t, t + air, up)); t += air + 0.045
        }
        let end = t - 0.045 + 0.11 + 0.05 * Double(n.soft), all = hops
        func give(_ up: CGFloat) -> CGFloat { min(0.15, min(0.13, 0.02 + 0.5 * up) * n.soft) }
        return Motion(end) { t in
            var p = Pose()
            p.squash(-give(all[0].up) * deep * CGFloat(bump(t, 0, all[0].from + 0.03)))
            for (i, h) in all.enumerated() {
                let k = (t - h.from) / (h.to - h.from)
                if k > 0, k < 1 {
                    p.up = h.up * CGFloat(4 * k * (1 - k))
                    p.squash(0.38 * h.up * n.soft * CGFloat(abs(1 - 2 * k) * bump(k, -0.1, 1.1)))
                }
                let last = i == all.count - 1
                p.squash(-(last ? give(h.up) : min(0.07, give(h.up))) * CGFloat(bump(t, h.to - 0.02, last ? h.to + 0.62 * (end - h.to) : h.to + 0.065)))
                if last { p.squash(0.28 * give(h.up) * CGFloat(bump(t, h.to + 0.5 * (end - h.to), end))) }
            }
            more(&p, t / end)
            return p
        }
    }
}

extension Pose {
    /// Taller and thinner above zero, lower and wider below.
    mutating func squash(_ s: CGFloat) { tall *= 1 + s; wide *= 1 - s * 0.8 }
}

extension Motion {
    static func hop(_ height: CGFloat, _ n: Nature) -> Motion {
        let up = min(0.24, height * n.hop)
        return Move.bouncing([up] + (0..<n.bounces).map { up * pow(0.34, CGFloat($0 + 1)) }, n) { p, k in p.with = 0.035 * CGFloat(bump(k, 0.35, 0.8)) }
    }
    static func rock(_ push: CGFloat, _ n: Nature) -> Motion {
        let r = PipView.dot / 2
        return Motion(PipView.swaying) { t in
            let k = t / PipView.swaying, turn = PipView.sway(push, at: t, n) * CGFloat(1 - ramp(k, 0.8, 1))
            return Pose(x: turn * r, turn: turn, with: 0.02 * CGFloat(bump(t, 0.18, 0.42)))
        }
    }
    static func lap(_ n: Nature) -> Motion {
        let up = 0.16 * min(1.2, 0.6 + 0.4 * n.hop)
        return Motion(1.25 * n.lap) { t in
            let t = t / n.lap
            var p = Pose()
            if t < 0.16 { p.turn = -0.16 * CGFloat(sin(t / 0.16 * .pi / 2)) } // a little back first
            else if t < 0.70 {
                let k = (t - 0.16) / 0.54
                p.turn = -0.16 + CGFloat(smooth(k)) * (2 * .pi + 0.32); p.up = up * CGFloat(4 * k * (1 - k))
            } else { // past twelve, and back to it
                let k = t - 0.70
                p.turn = 0.16 * CGFloat(exp(-6 * k) * cos(k * 2 * .pi * 2.2) * (1 - ramp(t, 1.1, 1.25)))
                p.squash(-0.06 * n.soft * CGFloat(bump(t, 0.68, 0.86)))
            }
            p.with = 0.08 * CGFloat(arc(t, 0.34, 0.62))
            return p
        }
    }
    static func fall(_ height: CGFloat, _ n: Nature) -> Motion {
        // The first moment is up in the air already, so nothing is seen standing there before it falls.
        let down = PipView.landing, end = 0.95
        var m = Motion(end) { t in
            var p = Pose()
            if t < down { let k = t / down; p.up = height * CGFloat(1 - k * k); p.squash(0.08 * n.soft) }
            else {
                let k = (t - down - 0.09) / 0.27
                if k > 0, k < 1 { p.up = min(0.2, height * 0.09) * n.hop * CGFloat(4 * k * (1 - k)) }
                p.squash(-0.18 * min(1.2, n.soft) * CGFloat(bump(t, down - 0.02, down + 0.18))); p.squash(-0.05 * n.soft * CGFloat(bump(t, down + 0.34, end)))
            }
            return p
        }
        let at = m.at
        m = Motion(from: end) { t in t <= 0 ? at(0.0001) : at(t) }
        return m
    }
    private init(from seconds: Double, _ at: @escaping (Double) -> Pose) { self.seconds = seconds; self.at = at }
}

// MARK: Shapes in time

/// 0 before `a`, 1 after `b`, straight in between.
func ramp(_ t: Double, _ a: Double, _ b: Double) -> Double { min(1, max(0, (t - a) / (b - a))) }
/// Slow at both ends.
func smooth(_ k: Double) -> Double { let k = min(1, max(0, k)); return k * k * (3 - 2 * k) }
/// Slower still.
func ease(_ k: Double) -> Double { let k = min(1, max(0, k)); return k * k * k * (k * (k * 6 - 15) + 10) }
/// Up and down again between `a` and `b`, without a corner at either end.
func bump(_ t: Double, _ a: Double, _ b: Double) -> Double { let k = ramp(t, a, b); return k <= 0 || k >= 1 ? 0 : (1 - cos(k * 2 * .pi)) / 2 }
/// Thrown up at `a` and down at `b`.
func arc(_ t: Double, _ a: Double, _ b: Double) -> Double { let k = ramp(t, a, b); return 4 * k * (1 - k) }
/// Up from `a` to `b`, there until `c`, down by `d`.
func plateau(_ t: Double, _ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Double { ease(ramp(t, a, b)) - ease(ramp(t, c, d)) }

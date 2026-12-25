import AppKit

/// What time and season it is in the town. It follows the clock on your Mac.
struct Weather: Equatable {
    enum Light { case dawn, day, dusk, night }
    typealias Air = World.Air
    /// `snow` is for the white pictures, which are icing in Sugar Town. Without a world there are only the seasons.
    var light: Light, snow: Bool, leaf: String, holiday: Holiday?, world: World?
    /// Rain on some days. The same all day.
    var rain = false
    /// A dry day after a wet one in Puddle Days.
    var bow = false
    /// What drifts through the air.
    var air = Air.none
    /// How far the moon is through its month, 0 to 1. Full at a half.
    var moon = 0.5
    /// Somebody changed the bulbs.
    var pink = false
    /// Christmas the way it always was: snow, lights in the trees and the big one by the water.
    var festive: Bool { holiday == .christmas && (world == nil || world == .christmas) }
    /// New Year's Eve and New Year's Day fall in Christmas, and get fireworks on top.
    var newYear = false
    static let snowyDay = { var w = Weather(); w.light = .day; w.snow = true; return w }()
    /// The same without the snow.
    var clear: Weather { var w = self; w.snow = false; return w }
    /// The tests set the clock.
    static var clock: () -> Date = Date.init

    init(_ date: Date = Weather.clock(), calendar: Calendar = .current, holiday: Holiday? = nil, world: World? = nil) {
        self.holiday = holiday; self.world = world
        let hour = Double(calendar.component(.hour, from: date)) + Double(calendar.component(.minute, from: date)) / 60
        let winter = cos(2 * .pi * Double((calendar.ordinality(of: .day, in: .year, for: date) ?? 1) + 10) / 365)
        // Close to what the sun does in the middle of the northern half, without asking where you are.
        let rise = 7 + winter, set = 19.2 - 2.2 * winter
        light = hour < rise - 0.6 || hour > set + 0.6 ? .night : hour < rise + 0.9 ? .dawn : hour > set - 0.9 ? .dusk : .day
        let month = calendar.component(.month, from: date), day = Int(calendar.startOfDay(for: date).timeIntervalSince1970 / 86400)
        snow = world?.white ?? (holiday == .christmas || [12, 1, 2].contains(month))
        leaf = [4, 5].contains(month) ? "oak-p" : [10, 11].contains(month) ? "oak-f" : "oak"
        if let world {
            rain = holiday == nil && Self.wet(day, one: world.rain)
            bow = world == .puddles && !rain && Self.wet(day - 1, one: world.rain)
            air = rain ? .none : light == .night ? world.air.night : world.air.day
        } else {
            rain = !snow && holiday == nil && [3, 4, 5, 9, 10, 11].contains(month) && (day &* 7919 + 13) % 6 == 0
            air = rain ? .none : snow ? .snow : [4, 5].contains(month) ? .petals : [10, 11].contains(month) ? .leaves : [6, 7, 8].contains(month) && light == .night ? .fireflies : .none
        }
        let since = date.timeIntervalSince1970 - 947_182_440 // a new moon in January 2000
        let md = calendar.dateComponents([.month, .day], from: date)
        newYear = holiday == .christmas && (md.month == 12 && md.day == 31 || md.month == 1 && md.day == 1)
        moon = (since / 2_551_442.9).truncatingRemainder(dividingBy: 1)
        if moon < 0 { moon += 1 }
    }
    /// The same answer for a day every time, in no pattern anyone would see.
    private static func wet(_ day: Int, one n: Int) -> Bool {
        guard n > 0 else { return false }
        var s = UInt64(bitPattern: Int64(day)) &* 0x9E3779B97F4A7C15
        s ^= s >> 31; s = s &* 0xBF58476D1CE4E5B9; s ^= s >> 29
        return s % UInt64(n) == 0
    }
    var dark: Bool { light == .night }
    /// No sun, clouds or water: the sky over the moon is black at noon too.
    var space: Bool { world == .moon }
    /// From the water at the front up to the top of the sky.
    var colors: [NSColor] {
        let all = Look.air.map { a in open.map { $0.blended(withFraction: dark || space ? 0.14 : 0.26, of: a) ?? $0 } } ?? open
        guard rain else { return all }
        let grey = dark ? NSColor(srgbRed: 0.14, green: 0.17, blue: 0.27, alpha: 1) : NSColor(srgbRed: 0.66, green: 0.73, blue: 0.79, alpha: 1)
        return all.map { $0.blended(withFraction: 0.55, of: grey) ?? $0 }
    }
    private var open: [NSColor] {
        func c(_ r: Double, _ g: Double, _ b: Double) -> NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: 1) }
        let dawn = [c(0.52, 0.76, 0.87), c(0.70, 0.86, 0.92), c(1.0, 0.86, 0.80), c(0.76, 0.80, 0.97)], dusk = [c(0.38, 0.45, 0.72), c(0.60, 0.55, 0.78), c(1.0, 0.70, 0.60), c(0.44, 0.37, 0.66)]
        func mix(_ a: [NSColor], _ b: [NSColor], _ k: [CGFloat]) -> [NSColor] { a.indices.map { a[$0].blended(withFraction: k[$0], of: b[$0]) ?? a[$0] } }
        guard let world, world != .christmas else {
            switch light {
            case .night: return [c(0.10, 0.16, 0.34), c(0.16, 0.24, 0.46), c(0.24, 0.27, 0.52), c(0.07, 0.09, 0.23)]
            case .dawn: return dawn
            case .dusk: return dusk
            case .day: return snow ? [c(0.55, 0.77, 0.87), c(0.72, 0.87, 0.93), c(0.94, 0.97, 1.0), c(0.76, 0.87, 0.97)]
                                   : [c(0.42, 0.76, 0.88), c(0.62, 0.86, 0.93), c(0.90, 0.97, 1.0), c(0.60, 0.82, 0.98)]
            }
        }
        // Dawn is this world's day with the morning in it, and dusk is halfway to its night with the evening in it.
        let day = world.day.map(Look.color), night = world.night.map(Look.color)
        switch light {
        case .day: return day
        case .night: return night
        case .dawn: return space ? mix(day, night, [0.4, 0.4, 0.3, 0.4]) : mix(day, dawn, [0.35, 0.4, 0.7, 0.5])
        case .dusk: return space ? mix(day, night, [0.6, 0.6, 0.5, 0.6]) : mix(mix(day, night, [0.45, 0.4, 0.25, 0.4]), dusk, [0.4, 0.45, 0.65, 0.5])
        }
    }
    var ink: NSColor { light == .night || light == .dusk || space ? .white : NSColor(srgbRed: 0.13, green: 0.18, blue: 0.32, alpha: 1) }
}

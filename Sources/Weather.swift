import AppKit

/// What time and season it is in the town. It follows the clock on your Mac.
struct Weather: Equatable {
    enum Light { case dawn, day, dusk, night }
    var light: Light, snow: Bool, leaf: String, holiday: Holiday?
    /// Rain on some days in spring and autumn. The same all day.
    var rain = false
    /// What drifts through the air.
    enum Air { case none, petals, leaves, fireflies }
    var air = Air.none
    /// How far the moon is through its month, 0 to 1. Full at a half.
    var moon = 0.5
    var festive: Bool { holiday == .christmas }
    /// New Year's Eve and New Year's Day fall in Christmas, and get fireworks on top.
    var newYear = false
    static let snowyDay = { var w = Weather(); w.light = .day; w.snow = true; return w }()
    /// The tests set the clock.
    static var clock: () -> Date = Date.init

    init(_ date: Date = Weather.clock(), calendar: Calendar = .current, holiday: Holiday? = nil) {
        self.holiday = holiday
        let hour = Double(calendar.component(.hour, from: date)) + Double(calendar.component(.minute, from: date)) / 60
        let winter = cos(2 * .pi * Double((calendar.ordinality(of: .day, in: .year, for: date) ?? 1) + 10) / 365)
        // Close to what the sun does in the middle of the northern half, without asking where you are.
        let rise = 7 + winter, set = 19.2 - 2.2 * winter
        light = hour < rise - 0.6 || hour > set + 0.6 ? .night : hour < rise + 0.9 ? .dawn : hour > set - 0.9 ? .dusk : .day
        let month = calendar.component(.month, from: date)
        snow = holiday == .christmas || [12, 1, 2].contains(month)
        leaf = [4, 5].contains(month) ? "oak-p" : [10, 11].contains(month) ? "oak-f" : "oak"
        let day = Int(calendar.startOfDay(for: date).timeIntervalSince1970 / 86400)
        rain = !snow && holiday == nil && [3, 4, 5, 9, 10, 11].contains(month) && (day &* 7919 + 13) % 6 == 0
        air = rain || snow ? .none : [4, 5].contains(month) ? .petals : [10, 11].contains(month) ? .leaves : [6, 7, 8].contains(month) && light == .night ? .fireflies : .none
        let since = date.timeIntervalSince1970 - 947_182_440 // a new moon in January 2000
        let md = calendar.dateComponents([.month, .day], from: date)
        newYear = holiday == .christmas && (md.month == 12 && md.day == 31 || md.month == 1 && md.day == 1)
        moon = (since / 2_551_442.9).truncatingRemainder(dividingBy: 1)
        if moon < 0 { moon += 1 }
    }
    var dark: Bool { light == .night }
    /// From the water at the front up to the top of the sky.
    var colors: [NSColor] {
        let clear = Look.air.map { a in self.clear.map { $0.blended(withFraction: dark ? 0.14 : 0.26, of: a) ?? $0 } } ?? self.clear
        guard rain else { return clear }
        let grey = dark ? NSColor(srgbRed: 0.14, green: 0.17, blue: 0.27, alpha: 1) : NSColor(srgbRed: 0.66, green: 0.73, blue: 0.79, alpha: 1)
        return clear.map { $0.blended(withFraction: 0.55, of: grey) ?? $0 }
    }
    private var clear: [NSColor] {
        func c(_ r: Double, _ g: Double, _ b: Double) -> NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: 1) }
        switch light {
        case .night: return [c(0.10, 0.16, 0.34), c(0.16, 0.24, 0.46), c(0.24, 0.27, 0.52), c(0.07, 0.09, 0.23)]
        case .dawn: return [c(0.52, 0.76, 0.87), c(0.70, 0.86, 0.92), c(1.0, 0.86, 0.80), c(0.76, 0.80, 0.97)]
        case .dusk: return [c(0.38, 0.45, 0.72), c(0.60, 0.55, 0.78), c(1.0, 0.70, 0.60), c(0.44, 0.37, 0.66)]
        case .day: return snow ? [c(0.55, 0.77, 0.87), c(0.72, 0.87, 0.93), c(0.94, 0.97, 1.0), c(0.76, 0.87, 0.97)]
                               : [c(0.42, 0.76, 0.88), c(0.62, 0.86, 0.93), c(0.90, 0.97, 1.0), c(0.60, 0.82, 0.98)]
        }
    }
    var ink: NSColor { light == .night || light == .dusk ? .white : NSColor(srgbRed: 0.13, green: 0.18, blue: 0.32, alpha: 1) }
}

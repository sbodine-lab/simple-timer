import AppKit

/// The town's year. One world is always on, from the first of the month to the last, and holidays are laid over it.
/// Everything here is data: what stands on the island, what is in the air, the sky, and what Pip keeps from it.
enum World: String, CaseIterable {
    case lights, sweets, puddles, bloom, clouds, beach, camp, moon, orchard, mushroom, railway, christmas

    var title: String {
        switch self {
        case .lights: "Northern Lights"
        case .sweets: "Sugar Town"
        case .puddles: "Puddle Days"
        case .bloom: "Blossom"
        case .clouds: "Cloud Kingdom"
        case .beach: "Beach Days"
        case .camp: "Summer Camp"
        case .moon: "Moon Base"
        case .orchard: "Apple Orchard"
        case .mushroom: "Mushroom Wood"
        case .railway: "Little Railway"
        case .christmas: "Christmas"
        }
    }
    /// Christmas runs from December 1 through New Year's Day. Every other world is its own month, and January starts on the 2nd.
    static func on(_ date: Date, _ calendar: Calendar = .current) -> World {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = calendar.timeZone
        let d = c.dateComponents([.month, .day], from: date), m = d.month ?? 1
        if m == 1, d.day == 1 { return .christmas }
        return [.lights, .sweets, .puddles, .bloom, .clouds, .beach, .camp, .moon, .orchard, .mushroom, .railway, .christmas][m - 1]
    }

    /// What drifts through the air by day and by night. Rain is a kind of weather and comes on some days only.
    enum Air: String { case none, snow, sprinkles, petals, seeds, gulls, fireflies, stars, leaves, steam, spores }
    var air: (day: Air, night: Air) {
        switch self {
        case .lights, .christmas: (.snow, .snow)
        case .sweets: (.sprinkles, .sprinkles)
        case .puddles: (.none, .none)
        case .bloom: (.petals, .petals)
        case .clouds: (.seeds, .none)
        case .beach: (.gulls, .none)
        case .camp: (.none, .fireflies)
        case .moon: (.stars, .stars)
        case .orchard: (.leaves, .none)
        case .mushroom: (.leaves, .spores)
        case .railway: (.leaves, .steam)
        }
    }
    /// The sky and the water, from the front of the water up to the top of the sky.
    var day: [Int] {
        switch self {
        case .lights: [0x8EC3DD, 0xB5DCEB, 0xEAF5FB, 0x9FC3EA]
        case .sweets: [0xF7B7CF, 0xFAD0DE, 0xFFF1E6, 0xBFE3F2]
        case .puddles: [0x6FA9BE, 0x9CC7D2, 0xE3EEF0, 0x93B4CC]
        case .bloom: [0x74C3D8, 0xA6DDE4, 0xFDEBF0, 0xA9CFF2]
        case .clouds: [0x9FCDF6, 0xC9E3FA, 0xFFF1DF, 0x5FA8F0]
        case .beach: [0x2FBFC9, 0x6FDCD8, 0xFFF4DC, 0x5CB8F5]
        case .camp: [0x4F9FA8, 0x84C2BE, 0xF6F0D2, 0x7DB9E6]
        case .moon: [0x2A2550, 0x3B3468, 0x544A86, 0x120E2C]
        case .orchard: [0x6FB4C6, 0xA5D3D6, 0xFFE9C4, 0x9CC6E8]
        case .mushroom: [0x5F9CA2, 0x9CC6B6, 0xFCE4C0, 0xA9B4E2]
        case .railway: [0x6FA5BE, 0xA8CBD5, 0xFFE0C4, 0xA9C0E4]
        case .christmas: [0x8CC4DE, 0xB8DEED, 0xF0F7FF, 0xC2DEF7]
        }
    }
    var night: [Int] {
        switch self {
        case .lights: [0x14284F, 0x1D3A63, 0x2C5577, 0x0A1030]
        case .sweets: [0x5A3A78, 0x7A4F92, 0xA86FA5, 0x2B1B4D]
        case .puddles: [0x1B2F4A, 0x294561, 0x3C5872, 0x111C33]
        case .bloom: [0x22305E, 0x3A4579, 0x6C5A8E, 0x131A3C]
        case .clouds: [0x3A4A82, 0x4F5F9C, 0x6C74B0, 0x121A44]
        case .beach: [0x0E3B5C, 0x17547A, 0x2A6B8C, 0x0A1838]
        case .camp: [0x102A3C, 0x1C4250, 0x33606A, 0x0A1530]
        case .moon: [0x17142F, 0x211C42, 0x322B5C, 0x07060F]
        case .orchard: [0x2A2E55, 0x40406B, 0x74527A, 0x171A3A]
        case .mushroom: [0x1D2146, 0x2F2F5E, 0x4B3D70, 0x0F0F2A]
        case .railway: [0x232C4C, 0x35406A, 0x5C4E72, 0x12172F]
        case .christmas: [0x1A2957, 0x293D75, 0x3D4585, 0x12173B]
        }
    }
    /// The beach around the island, by day and by night, where it is not plain sand.
    var shore: (day: Int, night: Int)? {
        switch self {
        case .sweets: (0xF6D9B0, 0x6E587E)
        case .moon: (0xA3A1BC, 0x4B4870)
        case .mushroom: (0xC9A988, 0x4C4560)
        default: nil
        }
    }
    /// Cloud Kingdom hangs over a bank of clouds and Moon Base stands on a dusty plain. Everywhere else there is water.
    var sea: Bool { self != .clouds && self != .moon }
    /// It rains on one day in this many, or never.
    var rain: Int { switch self { case .puddles: 2; case .bloom, .orchard, .mushroom, .railway: 6; default: 0 } }
    /// Roofs and trees wear the snowy pictures. In Sugar Town that is icing.
    var white: Bool { [.lights, .sweets, .christmas].contains(self) }
    /// What stands where trees would, each as often as it is listed. Pictures from Art/make-town.py and Art/town-worlds.py.
    var trees: [String] {
        switch self {
        case .lights: ["pine", "pine", "oak"]
        case .sweets: ["lolly", "lolly-b", "gumdrop", "cane"]
        case .puddles: ["oak", "pine", "oak"]
        case .bloom: ["oak-p", "oak-p", "tulips"]
        case .clouds: ["oak", "puff", "pine"]
        case .beach: ["palm", "palm", "palm-b"]
        case .camp: ["pine", "pine", "oak"]
        case .moon: ["moonrock", "crystal", "moonrock"]
        case .orchard: ["appletree", "appletree", "oak-f"]
        case .mushroom: ["shroom", "shroom-b", "oak-f"]
        case .railway: ["oak-f", "pine", "oak-f"]
        case .christmas: ["litpine", "litpine", "litpine", "oak", "oak"]
        }
    }
    /// The one big thing by the water, and the smaller ones around the island.
    var landmark: String {
        switch self {
        case .lights: "igloo"
        case .sweets: "gingerbread"
        case .puddles: "bigduck"
        case .bloom: "cherry"
        case .clouds: "aerostat"
        case .beach: "sandcastle"
        case .camp: "campfire"
        case .moon: "dome"
        case .orchard: "scarecrow"
        case .mushroom: "bigshroom"
        case .railway: "station"
        case .christmas: "bigtree"
        }
    }
    var pieces: [String] {
        switch self {
        case .lights: ["penguin", "iceberg"]
        case .sweets: ["donut", "gumdrop"]
        case .puddles: ["umbrella", "paperboat"]
        case .bloom: ["tulips", "swan"]
        case .clouds: ["aerostat-b", "aerostat-c", "kite"]
        case .beach: ["parasol", "surfboards"]
        case .camp: ["tent", "tent-b", "canoe"]
        case .moon: ["rover0", "rover1", "rover2", "rover3", "dish", "crater", "earth"]
        case .orchard: ["crates", "hay", "tractor"]
        case .mushroom: ["hedgehog", "stump"]
        case .railway: ["loco0", "loco1", "loco2", "loco3", "wagon0", "wagon1", "wagon2", "wagon3"]
        case .christmas: ["snowman", "sleigh"]
        }
    }
    /// Its own ground instead of grass, where there is one ("ground-moon").
    var ground: String { [.sweets, .beach, .moon, .orchard, .mushroom].contains(self) ? "ground-" + rawValue : "ground" }

    /// Said once at the top of the page, on its first day.
    var hello: String {
        switch self {
        case .lights: "Look up tonight"
        case .sweets: "Please don't lick the houses"
        case .puddles: "Boots on"
        case .bloom: "Everything's in bloom"
        case .clouds: "Mind the edge"
        case .beach: "Shoes off"
        case .camp: "The campfire's lit"
        case .moon: "Welcome to the moon"
        case .orchard: "Apples are in"
        case .mushroom: "Mind the mushrooms"
        case .railway: "All aboard"
        case .christmas: "The tree's up"
        }
    }
    /// The first day of its month, or January 2.
    static func opens(_ date: Date, _ calendar: Calendar = .current) -> World? {
        let w = on(date, calendar)
        return calendar.date(byAdding: .day, value: -1, to: date).map { on($0, calendar) } == w ? nil : w
    }

    /// Finish one session while a world is here and Pip keeps this from it.
    var outfit: Gift { Gift.worlds.first { $0.from == .world(self) }! }
}

/// What the town looks like all year. Holidays come over it, except in Plain.
enum WorldChoice: Equatable {
    /// `year` is the usual one. `plain` is only the seasons.
    case year, world(World), christmas, plain
    var title: String {
        switch self { case .year: "Changes with the year"; case .world(let w): w.title; case .christmas: "Always Christmas"; case .plain: "Plain" }
    }
}

extension Game {
    /// Saved where the holidays were: 0 goes by the calendar, 1 is always Christmas and 2 is none of it. A world picked by name is kept next to it.
    var worldChoice: WorldChoice {
        get {
            switch store.integer(forKey: "holiday") {
            case 1: .christmas
            case 2: .plain
            default: World(rawValue: store.string(forKey: "world") ?? "").map { .world($0) } ?? .year
            }
        }
        set {
            var picked: World?
            if case .world(let w) = newValue, w != .christmas { picked = w }
            store.set(newValue == .plain ? 2 : [.christmas, .world(.christmas)].contains(newValue) ? 1 : 0, forKey: "holiday")
            store.set(picked?.rawValue, forKey: "world")
        }
    }
    /// The usual one, every world you have been in, and the two that never change. Nothing here says what is still to come.
    var worldChoices: [WorldChoice] {
        var been = worldsKept
        if case .world(let w) = worldChoice, !been.contains(w) { been.append(w) }
        return [.year] + been.filter { $0 != .christmas }.map { .world($0) } + [.christmas, .plain]
    }
    /// The worlds with a finished session in them, in the order of the year.
    var worldsKept: [World] { let saved = store.stringArray(forKey: "worlds.kept") ?? []; return World.allCases.filter { saved.contains($0.rawValue) } }
    /// The one the town is in. Nothing in Plain.
    var world: World? {
        switch worldChoice { case .year: World.on(now()); case .world(let w): w; case .christmas: .christmas; case .plain: nil }
    }
    /// The town as it is this minute.
    var weather: Weather { Weather(holiday: holiday, world: world) }

    /// A session was finished: the world it was in can be picked again from now on, and so can the guest be asked back.
    func remember(_ at: Date) {
        let had = store.stringArray(forKey: "worlds.kept") ?? []
        if let here = world?.rawValue, !had.contains(here) { store.set(had + [here], forKey: "worlds.kept") }
        meet(Guest.now(at))
    }
}

extension AppDelegate {
    func setWorld(_ c: WorldChoice) {
        game.worldChoice = c
        decorate()
        sounds.play(.tap)
        today.refresh()
        settings.refresh()
    }
}

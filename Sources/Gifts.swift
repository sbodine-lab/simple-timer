import Foundation

/// Something Pip can wear, be, or have standing next to him, and how it comes.
/// Everything there is stands in this file. Nothing here is luck, nothing runs out, and nothing is ever taken back.
/// What is still to come is a surprise: the app never names or shows it before it is there.
struct Gift: Hashable {
    /// `back` is behind the ball, `side` stands beside it on the floor, and `skin` is the ball itself.
    enum Spot: CaseIterable { case skin, head, face, neck, back, side }
    let id: String, title: String, spot: Spot, from: From

    enum From: Hashable {
        /// Inside a present, where you pick one of two.
        case present
        /// The one thing inside this present.
        case milestone(Int)
        /// After five sessions that put up this building.
        case work(String)
        /// One session while the world or the holiday is here.
        case world(World), holiday(Holiday)
    }
    static let atWork = 5

    /// Two by two in the order they are offered. The one you leave comes round again after the last.
    static let pool: [Gift] = [
        p("flower", "flower", .head), p("party", "party hat", .head),
        p("glasses", "pair of glasses", .face), p("bow", "bow tie", .neck),
        p("duck", "duckling", .side), p("mug", "cup of cocoa", .side),
        p("orange", "coat of orange peel", .skin), p("tennis", "tennis ball look", .skin),
        p("scarf", "scarf", .neck), p("beanie", "bobble hat", .head),
        p("cape", "cape", .back), p("balloon", "balloon", .side),
        p("propeller", "propeller cap", .head), p("catears", "pair of cat ears", .head),
        p("beach", "beach ball look", .skin), p("basket", "basketball look", .skin),
        p("straw", "straw hat", .head), p("cowboy", "cowboy hat", .head),
        p("stars", "pair of star glasses", .face), p("bandana", "bandana", .neck),
        p("snail", "snail", .side), p("cactus", "small cactus", .side),
        p("backpack", "backpack", .back), p("wings", "pair of wings", .back),
        p("medal", "medal", .neck), p("grad", "graduation cap", .head),
        p("yarn", "ball of yarn look", .skin), p("melon", "watermelon look", .skin),
        p("frog", "frog hat", .head), p("viking", "viking helmet", .head),
        p("cat", "cat", .side), p("robot", "small robot", .side),
        p("wizard", "wizard hat", .head), p("tophat", "top hat", .head),
        p("marble", "marble look", .skin), p("eight", "eight ball look", .skin),
        p("pearls", "string of pearls", .neck), p("halo", "halo", .head),
        p("jetpack", "jetpack", .back), p("crown", "crown", .head),
        p("earth", "whole Earth look", .skin), p("patch", "pirate patch", .face),
    ]
    /// The big ones, with nothing to choose.
    static let milestones: [Gift] = [
        Gift(id: "gold", title: "golden shine", spot: .skin, from: .milestone(100)),
        Gift(id: "disco", title: "disco ball look", spot: .skin, from: .milestone(200)),
        Gift(id: "galaxy", title: "galaxy", spot: .skin, from: .milestone(300)),
    ]
    /// From what you do most.
    static let work: [Gift] = [
        w("nightcap", "nightcap", .head, "home"), w("tie", "tie", .neck, "tower"), w("pencil", "pencil", .head, "school"), w("monocle", "monocle", .face, "bank"),
        w("briefcase", "briefcase", .side, "shop"), w("trapper", "trapper hat", .head, "cabin"), w("books", "stack of books", .side, "library"), w("labgoggles", "pair of lab goggles", .face, "lab"),
        w("headphones", "pair of headphones", .head, "studio"), w("sweatband", "sweatband", .head, "gym"), w("captain", "captain's hat", .head, "lighthouse"), w("bowler", "bowler hat", .head, "hall"),
        w("beret", "beret", .head, "castle"), w("chef", "chef's hat", .head, "cafe"), w("sprout", "sprout", .head, "greenhouse"), w("stetho", "stethoscope", .neck, "hospital"),
        w("wig", "judge's wig", .head, "courthouse"), w("mask", "theater mask", .face, "theater"), w("cap", "ball cap", .head, "stadium"), w("hardhat", "hard hat", .head, "workshop"),
    ]
    /// From the time of year.
    static let worlds: [Gift] = [
        y("earmuffs", "pair of earmuffs", .head, .lights), y("lollipop", "lollipop", .side, .sweets), y("rainhat", "rain hat", .head, .puddles), y("flowercrown", "flower crown", .head, .bloom),
        y("aviator", "pair of flying goggles", .head, .clouds), y("shades", "pair of sunglasses", .face, .beach), y("ranger", "camp hat", .head, .camp), y("helmet", "space helmet", .head, .moon),
        y("apple", "apple stem", .head, .orchard), y("shroom", "mushroom cap", .head, .mushroom), y("conductor", "conductor's cap", .head, .railway),
        Gift(id: "santa", title: "Santa hat", spot: .head, from: .world(.christmas)),
    ]
    static let holidays: [Gift] = [
        Gift(id: "witch", title: "witch hat", spot: .head, from: .holiday(.halloween)),
        Gift(id: "bunny", title: "pair of bunny ears", spot: .head, from: .holiday(.easter)),
        Gift(id: "hearts", title: "pair of heart glasses", spot: .face, from: .holiday(.valentine)),
    ]
    static let everything = pool + milestones + work + worlds + holidays
    private static let named = Dictionary(uniqueKeysWithValues: everything.map { ($0.id, $0) })
    static func of(_ id: String) -> Gift? { named[id] }
    static let gold = named["gold"]!, santa = named["santa"]!, witch = named["witch"]!, bunny = named["bunny"]!, hearts = named["hearts"]!

    /// Sessions at which a present arrives: close together at first, then every ten. The last thing in the pool comes at 360.
    static let presents: [Int] = {
        var at = 0
        return [1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10].map { at += $0; return at } + (11...36).map { $0 * 10 }
    }()

    /// When the present after `n` others comes, leaving out the big ones. Once the list is through they keep to every ten,
    /// so whatever a later version adds to the pool arrives by itself.
    static func arrival(_ n: Int) -> Int { n < plain.count ? plain[n] : presents.last! + (n - plain.count + 1) * 10 }
    private static let plain = presents.filter { n in !milestones.contains { $0.from == .milestone(n) } }

    /// Two things that get in each other's way: nothing goes over glasses, and nothing under a glass helmet.
    func clashes(_ other: Gift) -> Bool {
        func over(_ a: Gift, _ b: Gift) -> Bool { b.spot == .face && ["helmet", "aviator"].contains(a.id) }
        return spot == other.spot || over(self, other) || over(other, self)
    }

    // MARK: In words

    private static func a(_ s: String) -> String { ("aeiou".contains(s.lowercased().first ?? "x") ? "an " : "a ") + s }
    /// As in "Pip got a cape".
    var a: String { Self.a(title) }
    /// Only the thing: "Star glasses", "Tennis ball".
    var name: String {
        var n = title
        for w in ["pair of ", "coat of ", "string of "] where n.hasPrefix(w) { n.removeFirst(w.count) }
        if n.hasSuffix(" look") { n.removeLast(5) }
        return n.prefix(1).uppercased() + n.dropFirst()
    }
    /// It alone, for a small picture. A ball is Pip himself, so it can have his eyes.
    func pictures(eyes: Bool) -> [String] { spot == .skin ? Pip.layers(.happy, [id], .ball) + (eyes ? ["eyes-happy"] : []) : ["wear-" + id] + front }
    /// The part of something on his back that lies on the ball in front: a collar, or straps. Few things have one.
    var front: [String] { let f = "wear-\(id)-front"; return spot == .back && Icon.has(f) ? [f] : [] }
    /// What to say when he has it on for the first time.
    var hooray: String {
        switch id {
        case "gold": "Pip turned gold!"
        case "earth": "I have OCEANS!"
        case "orange": "I’m an orange! Give me a squeeze!"
        default: spot == .skin ? "Pip is \(Self.a(name.lowercased()))!" : "Pip got \(a)!"
        }
    }

    private static func p(_ id: String, _ title: String, _ spot: Spot) -> Gift { Gift(id: id, title: title, spot: spot, from: .present) }
    private static func w(_ id: String, _ title: String, _ spot: Spot, _ b: String) -> Gift { Gift(id: id, title: title, spot: spot, from: .work(b)) }
    private static func y(_ id: String, _ title: String, _ spot: Spot, _ world: World) -> Gift { Gift(id: id, title: title, spot: spot, from: .world(world)) }
}

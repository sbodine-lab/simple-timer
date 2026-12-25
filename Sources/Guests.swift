import AppKit

/// Someone new comes to stay by the town every week, Monday to Sunday. It goes by the calendar, so it keeps going for years
/// without an update, and everyone has the same guest in the same week. Whoever you met can be asked back at any time.
struct Guest: Equatable {
    /// Out on the water, up in the air, or on the grass by the shore.
    enum Place { case sea, sky, land }
    let id: String, title: String, place: Place
    /// The picture's name in Art/town.
    var art: String { "guest-" + id }

    /// Sky, sea and land take turns, so no two weeks look alike.
    static let all = [
        Guest(id: "snowglobe", title: "a giant snow globe", place: .land), Guest(id: "pipballoon", title: "a balloon that looks like someone", place: .sky), Guest(id: "narwhal", title: "a narwhal", place: .sea),
        Guest(id: "teapot", title: "a giant teapot", place: .land), Guest(id: "skywhale", title: "a flying whale", place: .sky), Guest(id: "dino", title: "a dinosaur", place: .land),
        Guest(id: "pirate", title: "a pirate ship", place: .sea), Guest(id: "biplane", title: "a biplane", place: .sky), Guest(id: "bigcat", title: "a very big cat", place: .land),
        Guest(id: "sub", title: "a submarine", place: .sea), Guest(id: "ufo", title: "a flying saucer", place: .sky), Guest(id: "llamas", title: "three llamas", place: .land),
        Guest(id: "turtle", title: "a turtle with an island", place: .sea), Guest(id: "koi", title: "a flying koi", place: .sky), Guest(id: "circus", title: "a circus", place: .land),
        Guest(id: "liner", title: "an ocean liner", place: .sea), Guest(id: "icecream", title: "an ice cream truck", place: .land), Guest(id: "dragon", title: "a small dragon", place: .sky),
        Guest(id: "elephant", title: "an elephant", place: .land), Guest(id: "flamingo", title: "a flamingo float", place: .sea), Guest(id: "coaster", title: "a roller coaster", place: .land),
        Guest(id: "serpent", title: "a sea serpent", place: .sea), Guest(id: "giantbot", title: "a tall robot", place: .land), Guest(id: "chess", title: "a chess game", place: .land),
        Guest(id: "noodles", title: "a noodle stand", place: .land), Guest(id: "bookbus", title: "a book bus", place: .land),
    ]
    /// Weeks turn over with the themes. After all of them have been, they come in a different order, never the same one within 20 weeks.
    static func now(_ date: Date, in zone: TimeZone = .current) -> Guest {
        let n = Weekly.week(date, in: zone), c = Int((Double(n) / Double(all.count)).rounded(.down)), i = n + c * 5
        return all[(i % all.count + all.count) % all.count]
    }

    var name: String { title.prefix(1).uppercased() + title.dropFirst() }
    /// What a tap says. The week ends at four on Monday morning.
    func line(_ date: Date, in zone: TimeZone = .current, back: Bool = false) -> String {
        guard !back else { return name + ". Back for a visit." }
        var c = Calendar(identifier: .gregorian); c.timeZone = zone
        return name + (c.component(.weekday, from: Daily.day(date, c)) == 1 ? ". Here through today." : ". Here through Sunday.")
    }
}

/// The guest book.
extension Game {
    /// Everyone there was a session with, in the order they came.
    var guestsMet: [Guest] { (store.stringArray(forKey: "guests.met") ?? []).compactMap { id in Guest.all.first { $0.id == id } } }
    func meet(_ g: Guest) {
        let met = store.stringArray(forKey: "guests.met") ?? []
        if !met.contains(g.id) { store.set(met + [g.id], forKey: "guests.met") }
    }
    /// Someone from the book who is here as well.
    var guestBack: Guest? {
        get { let id = store.string(forKey: "guests.back"); return guestsMet.first { $0.id == id } }
        set { store.set(newValue?.id, forKey: "guests.back") }
    }
    /// Who is by the town, with what a tap says.
    var guests: [Visitors.Stay] {
        let date = now(), here = Guest.now(date)
        return [Visitors.Stay(guest: here, line: here.line(date))] + [guestBack].compactMap { $0 }.filter { $0 != here }.map { Visitors.Stay(guest: $0, line: $0.line(date, back: true)) }
    }
}

/// Two items for the menu under the town's name.
enum TownMenu {
    /// The worlds that can be picked.
    static func world(_ app: AppDelegate) -> NSMenuItem { world(app.game) { [weak app] in app?.setWorld($0) } }
    static func world(_ g: Game, set: @escaping (WorldChoice) -> Void) -> NSMenuItem {
        let sub = NSMenu(), all = g.worldChoices
        for c in all {
            if c == .christmas || c == all.dropFirst().first, sub.items.last?.isSeparatorItem == false { sub.addItem(.separator()) }
            sub.addItem(ActionItem(c == .year ? "Changes with the Year" : c.title, on: c == g.worldChoice) { set(c) })
        }
        return item("World", sub)
    }
    /// Everyone you met. Picking one asks them back, and picking them again says goodbye. Nothing at all while the book is empty.
    static func guestBook(_ app: AppDelegate) -> NSMenuItem? {
        guestBook(app.game) { [weak app] who in
            guard let app else { return }
            app.game.guestBack = app.game.guestBack == who ? nil : who
            app.sounds.play(.tap)
            app.today.refresh()
        }
    }
    static func guestBook(_ g: Game, pick: @escaping (Guest) -> Void) -> NSMenuItem? {
        let sub = NSMenu(), day = Weather.snowyDay.clear
        guard !g.guestsMet.isEmpty else { return nil }
        for who in g.guestsMet {
            let i = ActionItem(who.name, on: g.guestBack == who) { pick(who) }
            i.image = TownArt.icon(who.art, day)
            sub.addItem(i)
        }
        return item("Guest Book", sub)
    }
    private static func item(_ title: String, _ sub: NSMenu) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        i.submenu = sub
        return i
    }
}

import AppKit

/// Keeps you on task, kindly. Only while a timer runs, Pip looks at which app or website is in front.
/// Almost everything counts as work. The usual places to drift off to get one question: "is this for work?"
/// Say no and your time waits until you are back. Nothing is written down except places you said no to.
final class Focus {
    enum State: Equatable { case fine, asking(Place), away(Place) }
    /// What is in front of you, as far as Pip can tell. `usual` marks a place people often drift to, before anyone has said so.
    enum Sight {
        /// The lock screen, this app or a browser too busy to say. It means nothing either way.
        case nothing
        case at(Place, usual: Bool, Spot?)
    }

    private let defaults: UserDefaults
    var on: Bool { didSet { defaults.set(on, forKey: "focus.on"); if !on { settle(nil) } } }
    /// Places you said are not work, by id, with the name to show.
    private(set) var distractions: [String: String]
    private(set) var state = State.fine { didSet { if state != oldValue { onChange(oldValue, state) } } }
    private(set) var place: Place?
    /// Drifted off at least once in this session.
    private(set) var wandered = false
    /// The Mac has been told not to let us see websites, in at least one browser.
    var blocked: Bool { !silenced.isEmpty }
    private var silenced: Set<String> = [] { didSet { if silenced.isEmpty != oldValue.isEmpty { onBlocked() } } }
    /// A browser answered, or was not allowed to.
    func heard(_ browser: String, denied: Bool) { if denied { silenced.insert(browser) } else { silenced.remove(browser) } }
    var onBlocked: () -> Void = {}
    var onChange: (State, State) -> Void = { _, _ in }

    /// Where you were working, and where you went instead.
    private(set) var work: Spot?, strayed: Spot?
    /// Everywhere you worked in this session, and when you were last seen at it.
    private var worked: Set<String> = []
    private(set) var workedAt = Date.distantPast
    /// Where you went further than the one page that answered your question.
    private var browsed: Set<String> = []
    /// How often this session.
    private(set) var drifts = 0
    private var since = 0.0
    /// Seconds at the place where you are now.
    var stayed: Double { place == nil ? 0 : now() - since }
    /// What you said yes to today, so the same question never comes twice in a day. An app and its website are one place.
    private var excused: Set<String> = [], excusedOn = 0
    private var timer: Timer?
    private let queue = DispatchQueue(label: "focus", qos: .utility)
    private var asking = false, round = 0

    /// The clocks, and the look at the screen. The checks bring their own.
    var now: () -> Double = { Focus.now }, date: () -> Date = { Date() }
    var see: (@escaping (Sight) -> Void) -> Void = { $0(.nothing) }

    /// Time to glance at something, or to get back, before anything happens.
    static let glance = 4.0, grace = 10.0, patience = 12.0

    init(defaults: UserDefaults) {
        self.defaults = defaults
        on = defaults.bool(forKey: "focus.on")
        let places = defaults.dictionary(forKey: "focus.places") as? [String: String] ?? [:]
        distractions = Dictionary(places.map { (Self.renamed($0), $1) }) { a, _ in a }
        Self.off = Set((defaults.stringArray(forKey: "focus.off") ?? []).map(Self.renamed)); Self.added = Set((defaults.stringArray(forKey: "focus.added") ?? []).map(Self.renamed))
        see = { [weak self] in self?.lookAtTheScreen($0) }
    }

    // MARK: Watching

    /// A new session starts with a clean slate, apart from today's answers.
    func begin() {
        let day = Calendar.current.ordinality(of: .day, in: .era, for: Daily.day(date(), .current)) ?? 0
        if day != excusedOn { excused = []; excusedOn = day }
        worked = []; browsed = []; workedAt = .distantPast
        wandered = false; drifts = 0; work = nil; strayed = nil; since = 0; place = nil; state = .fine
    }
    /// Asks about everything again.
    func forget() { excused = [] }

    /// Looks around while there is something to look after, and does nothing at all otherwise.
    func watch(_ active: Bool) {
        let active = active && on
        guard active != (timer != nil) else { return }
        timer?.invalidate(); timer = nil
        round += 1
        guard active else { settle(nil); return }
        let t = Timer(timeInterval: 1.5, repeats: true) { [weak self] _ in self?.look() }
        t.tolerance = 0.5
        RunLoop.main.add(t, forMode: .common)
        timer = t
        look()
    }

    var watching: Bool { timer != nil }

    /// Tests say where you are themselves, without looking at the real screen.
    var looks = true

    func look() {
        guard looks, !asking else { return }
        switch Calls.known {
        case nil: return // not known yet, and the next look comes soon
        case true?: place = nil; if case .asking = state { state = .fine }; return // never in the middle of a call
        case false?: break
        }
        asking = true
        let mine = round
        see { [weak self] sight in
            guard let self else { return }
            asking = false
            guard mine == round, case .at(let p, let usual, let spot) = sight else { return }
            arrive(p, usual: usual, at: now(), spot: spot)
        }
    }

    private func lookAtTheScreen(_ tell: @escaping (Sight) -> Void) {
        guard let front = NSWorkspace.shared.frontmostApplication, front != .current, let id = front.bundleIdentifier, !Self.quiet.contains(id) else { return tell(.nothing) }
        let app = Place(id: id, name: front.localizedName ?? id)
        func at(_ p: Place, _ usual: Bool, _ address: String? = nil) { tell(.at(p, usual: usual, Spot(app: front, address: address, place: p))) }
        if let home = Self.website(of: front).flatMap(Self.place) { return at(home, Self.often(home.id)) }
        switch Browser.kind(of: front) {
        case .other: at(app, Self.offDuty(front))
        case .silent: at(app, false) // Firefox and the like cannot say where you are, so they are never asked, and neither are you
        case .reads(let browser):
            let pid = front.processIdentifier
            queue.async { [weak self] in
                let answer = browser.address(pid)
                DispatchQueue.main.async {
                    self?.heard(id, denied: answer == .denied)
                    guard answer != .busy, NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return tell(.nothing) }
                    let address: String? = if case .page(let a) = answer { a } else { nil }
                    if Blocker.isOwn(address) { return tell(.nothing) } // where a blocked site was: neither work nor drifting
                    // A blank tab, or a browser that may not say, is just the browser.
                    let p = address.flatMap(Self.place) ?? app
                    at(p, Self.often(p.id), address)
                }
            }
        }
    }

    /// Where you are compared with your work, for when a break ends. `lost` is a place where you might be working too.
    enum Whereabouts { case back, lost, drifting, unknown }
    func whereabouts(_ tell: @escaping (Whereabouts) -> Void) {
        guard looks else { return tell(.unknown) }
        see { [weak self] sight in
            guard let self, case .at(let p, let usual, _) = sight else { return tell(.unknown) }
            if p.id == work?.place.id || worked.contains(p.id) || isExcused(p.id) { return tell(.back) }
            tell(isMarked(p.id) || usual ? .drifting : .lost)
        }
    }

    func isExcused(_ id: String) -> Bool { excused.contains(Self.same(id)) }
    func isMarked(_ id: String) -> Bool { let s = Self.same(id); return distractions.contains { Self.same($0.key) == s } }

    /// `usual` marks a place people often drift to, before anyone has said so.
    func arrive(_ p: Place, usual: Bool? = nil, at now: Double, spot: Spot? = nil) {
        var p = p, usual = usual ?? Self.often(p.id)
        // The page that answers a question is fine, until you went on from there or said that this site is not work.
        if p.id.hasSuffix(Self.answer) {
            let site = Place(id: Self.whole(p.id), name: p.name)
            if browsed.contains(site.id) || isMarked(site.id) { p = site; usual = Self.often(site.id) }
        }
        if p != place { place = p; since = now }
        let stay = now - since, marked = isMarked(p.id), fine = isExcused(p.id) || !marked && !usual
        // Somewhere you stayed a moment, and nobody minds, is where you work.
        if fine {
            if stay >= 6 { worked.insert(p.id) }
            if stay >= 6 || worked.contains(p.id) || work == nil { if let spot { work = spot }; workedAt = date() }
        } else {
            if let spot { strayed = spot }
            if stay >= Self.glance { browsed.insert(p.id) }
        }
        if fine { state = .fine }
        else if case .away = state { state = .away(p) }
        else if marked { if stay >= (drifts > 0 ? Self.glance : Self.grace) { drift(p) } else { state = .fine } }
        else if stay >= Self.glance + Self.patience { drift(p) }
        else { state = stay >= Self.glance ? .asking(p) : .fine }
    }

    private func drift(_ p: Place) { wandered = true; drifts += 1; state = .away(p) }
    private func settle(_ p: Place?) { place = p; since = 0; state = .fine }

    // MARK: Answering

    /// Yes counts for today, so tomorrow's videos still get the question.
    func answer(_ work: Bool) {
        guard case .asking(let p) = state else { return }
        if work { excused.insert(Self.same(p.id)); state = .fine } else { mark(p); drift(p) }
    }
    /// Carrying on while away means it was work after all.
    func forgive() {
        guard case .away(let p) = state else { return }
        excused.insert(Self.same(p.id))
        state = .fine
    }
    /// It was work after all, for the rest of the day.
    func excuse(_ p: Place) { excused.insert(Self.same(p.id)); place = nil; state = .fine }
    func mark(_ p: Place) { distractions[Self.whole(p.id)] = p.name; excused.remove(Self.same(p.id)); defaults.set(distractions, forKey: "focus.places") }
    func unmark(_ id: String) { distractions = distractions.filter { Self.same($0.key) != Self.same(id) }; excused.insert(Self.same(id)); defaults.set(distractions, forKey: "focus.places") }
    /// Turns one usual place, or one you added, on or off.
    func set(_ id: String, asks: Bool) {
        if Self.isUsual(id) { if asks { Self.off.remove(id) } else { Self.off.insert(id) } }
        else if asks { Self.added.insert(id) } else { Self.added.remove(id) }
        defaults.set(Array(Self.off).sorted(), forKey: "focus.off"); defaults.set(Array(Self.added).sorted(), forKey: "focus.added")
    }

    static var now: Double { ProcessInfo.processInfo.systemUptime }
    static let quiet: Set<String> = ["com.apple.loginwindow", "com.apple.ScreenSaver.Engine", "com.apple.SecurityAgent", "com.apple.UserNotificationCenter",
                                     "com.apple.dock", "com.apple.Spotlight", "com.apple.controlcenter", "com.apple.notificationcenterui"]

    // MARK: Asking the Mac

    /// Asks for permission right when you switch this on, not in the middle of your work.
    func askPermission() {
        guard looks else { return }
        let open = NSWorkspace.shared.runningApplications.compactMap { a in if case .reads = Browser.kind(of: a), let id = a.bundleIdentifier { (id, a.processIdentifier) } else { nil } }
        queue.async { [weak self] in
            for (id, pid) in open {
                let d = NSAppleEventDescriptor(processIdentifier: pid)
                let denied = AEDeterminePermissionToAutomateTarget(d.aeDesc, typeWildCard, typeWildCard, true) == OSStatus(errAEEventNotPermitted)
                DispatchQueue.main.async { self?.heard(id, denied: denied) }
            }
        }
    }
}

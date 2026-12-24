import AppKit

/// Keeps you on task, kindly. Only while a timer runs, Pip looks at which app or website is in front.
/// Almost everything counts as work. The usual places to drift off to get one question: "is this for work?"
/// Say no and your time waits until you are back. Nothing is written down except places you said no to.
final class Focus {
    struct Place: Equatable { let id: String, name: String }
    enum State: Equatable { case fine, asking(Place), away(Place) }

    private let defaults: UserDefaults
    var on: Bool { didSet { defaults.set(on, forKey: "focus.on"); if !on { settle(nil) } } }
    /// Places you said are not work, by id, with the name to show.
    private(set) var distractions: [String: String]
    private(set) var state = State.fine { didSet { if state != oldValue { onChange(oldValue, state) } } }
    private(set) var place: Place?
    /// Drifted off at least once in this session.
    private(set) var wandered = false
    /// The Mac has been told not to let us see websites.
    private(set) var blocked = false { didSet { if blocked != oldValue { onBlocked() } } }
    var onBlocked: () -> Void = {}
    var onChange: (State, State) -> Void = { _, _ in }

    /// Where you were working, and where you went instead.
    private(set) var work: Spot?, strayed: Spot?
    /// How often this session.
    private(set) var drifts = 0
    private var since = 0.0
    private var excused: Set<String> = []
    private var timer: Timer?
    private let queue = DispatchQueue(label: "focus", qos: .utility)
    private var asking = false, round = 0

    /// Time to glance at something, or to get back, before anything happens.
    static let glance = 4.0, grace = 10.0, patience = 12.0

    init(defaults: UserDefaults) {
        self.defaults = defaults
        on = defaults.bool(forKey: "focus.on")
        distractions = defaults.dictionary(forKey: "focus.places") as? [String: String] ?? [:]
    }

    // MARK: Watching

    /// A new session starts with a clean slate.
    func begin() { excused = []; wandered = false; drifts = 0; work = nil; strayed = nil; since = 0; place = nil; state = .fine }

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

    /// Tests say where you are themselves, without looking at the real screen.
    var looks = true

    func look() {
        guard looks, let front = NSWorkspace.shared.frontmostApplication, front != .current, let id = front.bundleIdentifier else { return }
        if Self.quiet.contains(id) { return } // the lock screen and such change nothing
        let name = front.localizedName ?? id
        if let home = Self.website(of: front) { return arrive(Self.site(home), at: Self.now, spot: Spot(app: front, address: nil, place: Self.site(home))) }
        guard let kind = Self.browsers[id] else {
            return arrive(Place(id: id, name: name), usual: Self.offDuty(front), at: Self.now, spot: Spot(app: front, address: nil, place: Place(id: id, name: name)))
        }
        guard !asking else { return }
        asking = true
        let mine = round, pid = front.processIdentifier
        queue.async { [weak self] in
            let (address, denied) = Self.address(pid, kind)
            DispatchQueue.main.async {
                guard let self else { return }
                self.asking = false
                self.blocked = denied
                guard mine == self.round, NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return }
                // A blank tab, or a browser that will not say, is just the browser.
                let p = address.flatMap(Self.host).map(Self.site) ?? Place(id: id, name: name)
                self.arrive(p, at: Self.now, spot: Spot(app: front, address: address, place: p))
            }
        }
    }

    /// `usual` marks a place people often drift to, before anyone has said so.
    func arrive(_ p: Place, usual: Bool? = nil, at now: Double, spot: Spot? = nil) {
        if p != place { place = p; since = now }
        let stay = now - since
        // Somewhere you stayed a moment, and nobody minds, is where you work.
        let off = !excused.contains(p.id) && (distractions[p.id] != nil || usual ?? Self.often(p.id))
        if let spot { if off { strayed = spot } else if stay >= 6 || work == nil { work = spot } }
        if excused.contains(p.id) { state = .fine }
        else if distractions[p.id] != nil { if case .away = state { state = .away(p) } else if stay >= (drifts > 0 ? Self.glance : Self.grace) { drift(p) } else { state = .fine } }
        else if usual ?? Self.often(p.id) { if case .away = state { state = .away(p) } else if stay >= Self.glance + Self.patience { drift(p) } else if stay >= Self.glance { state = .asking(p) } else { state = .fine } }
        else { state = .fine }
    }

    private func drift(_ p: Place) { wandered = true; drifts += 1; state = .away(p) }
    private func settle(_ p: Place?) { place = p; since = 0; state = .fine }

    // MARK: Answering

    /// Yes counts for this session only, so tomorrow's videos still get the question.
    func answer(_ work: Bool) {
        guard case .asking(let p) = state else { return }
        if work { excused.insert(p.id); state = .fine } else { mark(p); drift(p) }
    }
    /// Carrying on while away means it was work after all.
    func forgive() {
        guard case .away(let p) = state else { return }
        excused.insert(p.id)
        state = .fine
    }
    /// It was work after all, for the rest of this session.
    func excuse(_ p: Place) { excused.insert(p.id); place = nil; state = .fine }
    func mark(_ p: Place) { distractions[p.id] = p.name; excused.remove(p.id); defaults.set(distractions, forKey: "focus.places") }
    func unmark(_ id: String) { distractions[id] = nil; excused.insert(id); defaults.set(distractions, forKey: "focus.places") }

    // MARK: Knowing places

    static var now: Double { ProcessInfo.processInfo.systemUptime }
    static let quiet: Set<String> = ["com.apple.loginwindow", "com.apple.ScreenSaver.Engine", "com.apple.SecurityAgent", "com.apple.UserNotificationCenter",
                                     "com.apple.dock", "com.apple.Spotlight", "com.apple.controlcenter", "com.apple.notificationcenterui"]
    private static let usualSites: Set<String> = [
        "youtube.com", "instagram.com", "tiktok.com", "x.com", "twitter.com", "facebook.com", "reddit.com", "netflix.com", "twitch.tv", "hulu.com",
        "disneyplus.com", "max.com", "hbomax.com", "primevideo.com", "peacocktv.com", "paramountplus.com", "pinterest.com", "snapchat.com", "threads.net", "threads.com",
        "tumblr.com", "9gag.com", "imgur.com", "discord.com", "messenger.com", "espn.com", "buzzfeed.com", "tmz.com", "roblox.com", "chess.com", "bsky.app",
    ]
    private static let usualApps: Set<String> = ["com.apple.MobileSMS", "com.apple.TV", "com.hnc.Discord", "com.valvesoftware.steam", "net.whatsapp.WhatsApp", "com.apple.Chess"]

    static func often(_ id: String) -> Bool {
        if id.hasPrefix("site:") { return usualSites.contains(String(id.dropFirst(5))) }
        return usualApps.contains(id)
    }
    /// Apps say what they are for. Games and social apps are rarely work.
    private static func offDuty(_ app: NSRunningApplication) -> Bool {
        if let id = app.bundleIdentifier, usualApps.contains(id) { return true }
        let kind = app.bundleURL.flatMap(Bundle.init(url:))?.infoDictionary?["LSApplicationCategoryType"] as? String ?? ""
        return kind.hasSuffix("games") || kind.hasSuffix("social-networking") || kind.hasSuffix("entertainment")
    }

    /// "https://m.youtube.com/watch?v=1" is youtube.com. A usual place is known by its own name; anything else keeps its full one.
    static func host(_ address: String) -> String? {
        guard let u = URLComponents(string: address), ["http", "https"].contains(u.scheme?.lowercased() ?? ""), var h = u.host?.lowercased(), !h.isEmpty else { return nil }
        if h.hasPrefix("www.") { h.removeFirst(4) }
        if h == "music.youtube.com" || h == "studio.youtube.com" { return h } // music and your own channel are not drifting
        return usualSites.first { h == $0 || h.hasSuffix("." + $0) } ?? h
    }
    static func site(_ host: String) -> Place {
        let names = ["youtube.com": "YouTube", "x.com": "X", "twitter.com": "X", "tiktok.com": "TikTok", "hbomax.com": "HBO Max", "espn.com": "ESPN", "disneyplus.com": "Disney+", "primevideo.com": "Prime Video", "twitch.tv": "Twitch"]
        let short = host.split(separator: ".").first.map(String.init) ?? host
        return Place(id: "site:" + host, name: names[host] ?? (usualSites.contains(host) ? short.prefix(1).uppercased() + short.dropFirst() : host))
    }

    /// A website installed as an app from Chrome.
    private static func website(of app: NSRunningApplication) -> String? {
        guard app.bundleIdentifier?.contains(".app.") == true, let info = app.bundleURL.flatMap(Bundle.init(url:))?.infoDictionary else { return nil }
        return (info["CrAppModeShortcutURL"] as? String).flatMap(host)
    }

    // MARK: Asking the browser

    enum Kind { case chrome, safari }
    static let browsers: [String: Kind] = [
        "com.google.Chrome": .chrome, "com.google.Chrome.beta": .chrome, "com.google.Chrome.canary": .chrome, "com.brave.Browser": .chrome,
        "com.microsoft.edgemac": .chrome, "com.vivaldi.Vivaldi": .chrome, "company.thebrowser.Browser": .chrome, "company.thebrowser.dia": .chrome,
        "com.apple.Safari": .safari,
    ]

    /// "URL of active tab of front window", without going through a script. Only the address is read, never the page.
    static func question(_ kind: Kind) -> NSAppleEventDescriptor {
        func code(_ s: String) -> OSType { s.utf8.reduce(0) { $0 << 8 | OSType($1) } }
        func object(_ want: String, _ form: String, _ data: NSAppleEventDescriptor, of parent: NSAppleEventDescriptor) -> NSAppleEventDescriptor {
            let r = NSAppleEventDescriptor.record()
            r.setDescriptor(.init(typeCode: code(want)), forKeyword: code("want"))
            r.setDescriptor(.init(enumCode: code(form)), forKeyword: code("form"))
            r.setDescriptor(data, forKeyword: code("seld"))
            r.setDescriptor(parent, forKeyword: code("from"))
            return r.coerce(toDescriptorType: code("obj "))!
        }
        let window = object("cwin", "indx", .init(int32: 1), of: .null())
        let tab = object("prop", "prop", .init(typeCode: code(kind == .chrome ? "acTa" : "cTab")), of: window)
        return object("prop", "prop", .init(typeCode: code(kind == .chrome ? "URL " : "pURL")), of: tab)
    }

    /// Finds the tab showing this page and puts it, and its window, in front. False if it is not open any more.
    static func choose(_ address: String, _ pid: pid_t, _ kind: Kind) -> Bool {
        func code(_ s: String) -> OSType { s.utf8.reduce(0) { $0 << 8 | OSType($1) } }
        func object(_ want: String, _ form: String, _ data: NSAppleEventDescriptor, of parent: NSAppleEventDescriptor) -> NSAppleEventDescriptor {
            let r = NSAppleEventDescriptor.record()
            r.setDescriptor(.init(typeCode: code(want)), forKeyword: code("want"))
            r.setDescriptor(.init(enumCode: code(form)), forKeyword: code("form"))
            r.setDescriptor(data, forKeyword: code("seld"))
            r.setDescriptor(parent, forKeyword: code("from"))
            return r.coerce(toDescriptorType: code("obj "))!
        }
        func send(_ id: AEEventID, _ thing: NSAppleEventDescriptor, _ value: NSAppleEventDescriptor? = nil) -> NSAppleEventDescriptor? {
            let e = NSAppleEventDescriptor(eventClass: AEEventClass(kAECoreSuite), eventID: id, targetDescriptor: .init(processIdentifier: pid),
                                           returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
            e.setParam(thing, forKeyword: keyDirectObject)
            if let value { e.setParam(value, forKeyword: code("data")) }
            guard let r = try? e.sendEvent(options: [.waitForReply], timeout: 2), r.paramDescriptor(forKeyword: code("errn")) == nil else { return nil }
            return r
        }
        var ordinal = code("all ").bigEndian
        let every = NSAppleEventDescriptor(descriptorType: code("abso"), bytes: &ordinal, length: 4)!
        let tabClass = kind == .chrome ? "CrTb" : "bTab", url = kind == .chrome ? "URL " : "pURL"
        for i in 1...12 {
            let window = object("cwin", "indx", .init(int32: Int32(i)), of: .null())
            guard let list = send(AEEventID(kAEGetData), object("prop", "prop", .init(typeCode: code(url)), of: object(tabClass, "indx", every, of: window)))?.paramDescriptor(forKeyword: keyDirectObject) else { break }
            guard list.numberOfItems > 0, let j = (1...list.numberOfItems).first(where: { list.atIndex($0)?.stringValue == address }) else { continue }
            func property(_ name: String) -> NSAppleEventDescriptor { object("prop", "prop", .init(typeCode: code(name)), of: window) }
            let set = kind == .chrome ? send(AEEventID(kAESetData), property("acTI"), .init(int32: Int32(j)))
                                      : send(AEEventID(kAESetData), property("cTab"), object("bTab", "indx", .init(int32: Int32(j)), of: window))
            guard set != nil else { return false }
            if i > 1 { _ = send(AEEventID(kAESetData), property("pidx"), .init(int32: 1)) }
            return true
        }
        return false
    }

    private static func address(_ pid: pid_t, _ kind: Kind) -> (String?, denied: Bool) {
        let e = NSAppleEventDescriptor(eventClass: AEEventClass(kAECoreSuite), eventID: AEEventID(kAEGetData), targetDescriptor: .init(processIdentifier: pid),
                                       returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
        e.setParam(question(kind), forKeyword: keyDirectObject)
        do {
            let r = try e.sendEvent(options: [.waitForReply], timeout: 2)
            return (r.paramDescriptor(forKeyword: keyDirectObject)?.stringValue, false)
        } catch { return (nil, (error as NSError).code == errAEEventNotPermitted) }
    }

    /// Asks for permission right when you switch this on, not in the middle of your work.
    func askPermission() {
        guard looks else { return }
        let open = NSWorkspace.shared.runningApplications.filter { Self.browsers[$0.bundleIdentifier ?? ""] != nil }.map(\.processIdentifier)
        queue.async { [weak self] in
            var denied = false
            for pid in open {
                let d = NSAppleEventDescriptor(processIdentifier: pid)
                if AEDeterminePermissionToAutomateTarget(d.aeDesc, typeWildCard, typeWildCard, true) == OSStatus(errAEEventNotPermitted) { denied = true }
            }
            DispatchQueue.main.async { self?.blocked = denied }
        }
    }
}

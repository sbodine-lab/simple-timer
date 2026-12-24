import AppKit
import ServiceManagement

/// The home window. Today has one plot for each session you want to do and a building for each you finished;
/// Town has everything you ever built, and Pip has the presents.
final class Today: NSObject, NSTextFieldDelegate {
    private unowned let app: AppDelegate
    private(set) var window: QuietWindow?
    private var street: StreetView?
    private var game: Game { app.game }
    private var adding = false
    private var entry: TimeEntry?
    private var typed = ""
    /// Asked for a new time while a timer is on.
    private var renewing = false
    private var timeLine: NSTextField?
    private var shownState = ""
    private var state: String { app.model.hasTimer && !app.model.finished ? app.model.running ? "running" : app.model.held ? "held" : "paused" : "none" }

    init(app: AppDelegate) { self.app = app }

    /// `built` drops the newest building into place; meeting the goal makes the whole street hop.
    func show(takeFocus: Bool, built: Bool = false) {
        let w = window ?? QuietWindow()
        window = w
        adding = false; dating = false
        if !w.isVisible { typed = ""; renewing = false; undo = nil; weekBack = 0; if noteSeen { note = nil }; tab = .today; if !built { game.newGift = nil } }
        if built { tab = .today }
        build()
        let opens = !w.isVisible
        w.present(takeFocus: takeFocus)
        if opens, let sheet = stage?.sheet { Feel.enter((sheet.subviews.first as? NSStackView)?.views ?? []); pip?.pop() }
        if takeFocus { focusEntry() }
        let weather = Weather(holiday: game.holiday)
        TownArt.warm(TownScene.names(game.town, weather), weather)
        if built {
            if let street { street.celebrate(all: game.goalMet) } else { pip?.hop(0.16) }
            // One soft knock as it touches down.
            app.sounds.play(.land, after: 0.1)
        }
    }

    func refresh() { if let window, window.isVisible, !adding, !dating { build() } }

    /// Keeps the time left right without rebuilding the window every second.
    func timeChanged() {
        if state + (aim ?? "") != shownState { refresh() } else { timeLine?.stringValue = left; moveOn() }
    }
    /// What this timer is to finish, if anything.
    private var aim: String? { state == "none" ? nil : app.aims.now?.text }
    private var left: String { app.model.displayText + (app.model.running ? " left" : app.model.held ? " left, waiting for you" : " left, paused") }

    /// Ready to type a time as soon as the window opens.
    private func focusEntry() {
        guard !adding, !dating, let field = entry?.field, let window, window.isKeyWindow else { return }
        window.makeFirstResponder(field)
        field.currentEditor()?.selectedRange = NSRange(location: field.stringValue.count, length: 0)
    }

    private static let width: CGFloat = 380

    /// The window has two sides, the day and the town. Behind Pip are the outfits.
    enum Tab: String, CaseIterable { case today = "Today", town = "Town", pip = "Pip" }
    private(set) var tab = Tab.today
    private var pip: PipView?
    private var town: TownScene?

    func open(_ t: Tab) {
        guard t != tab || game.newGift != nil else { return }
        let all = Tab.allCases, side: CGFloat = game.newGift != nil || all.firstIndex(of: t)! > all.firstIndex(of: tab)! ? 1 : -1
        tab = t
        game.newGift = nil
        app.sounds.play(.tap)
        build(from: side)
    }

    private var mood: Mood {
        if game.onBreak { return .rest }
        switch state { case "running": return .work; case "held": return .wait; case "paused": return .rest; default: return game.goalMet ? .cheer : .happy }
    }

    /// The tabs and the gear stay put; only what is under them changes.
    private(set) var stage: Stage?
    private func makeStage(_ width: CGFloat) -> Stage {
        let gear = NSButton(image: symbol("gearshape.fill", 13, .medium, .secondaryLabelColor)!, target: self, action: #selector(settings))
        gear.isBordered = false
        gear.refusesFirstResponder = true
        gear.toolTip = "Settings"
        gear.setAccessibilityLabel("Settings")
        let s = Stage(tabs: [Tab.today, .town].map { t in TextTab(t.rawValue) { [weak self] in self?.open(t) } }, gear: gear, width: width)
        stage = s
        return s
    }

    private var high: CGFloat = 0
    /// `side` is where a new page comes in from.
    private func build(from side: CGFloat = 0) {
        guard let window else { return }
        entry = nil; timeLine = nil; street = nil; town = nil; pip = nil
        shownState = state + (aim ?? "")
        let stack = NSStackView(views: game.newGift.map(giftPage) ?? (tab == .today ? todayPage() : tab == .town ? townPage() : pipPage()))
        stack.orientation = .vertical
        stack.spacing = 20
        for v in stack.views { // small words belong to what is above them
            if v.identifier?.rawValue == "title", tab != .today || game.newGift != nil || said { stack.setCustomSpacing(2, after: v) }
            if v is TimeEntry { stack.setCustomSpacing(6, after: v) }
            if v === pip || v.identifier?.rawValue == "pip" { stack.setCustomSpacing(12, after: v) }
        }
        stack.edgeInsets = NSEdgeInsets(top: 52, left: 30, bottom: 26, right: 30)
        if tab == .town, game.newGift == nil { stack.edgeInsets = NSEdgeInsets(top: 48, left: 12, bottom: 24, right: 12) }
        stack.widthAnchor.constraint(equalToConstant: Self.width + 60).isActive = true
        var size = stack.fittingSize
        // The three pages share one height. Resizing a window is the one thing that cannot be made smooth, so only the page moves.
        if tab == .today, game.newGift == nil { high = size.height } else if size.height < high {
            let spare = high - size.height, v = stack.views
            if tab != .town || game.newGift != nil {
                stack.edgeInsets.top += spare / 2
                stack.edgeInsets.bottom += spare / 2
            } else { stack.setCustomSpacing(20 + spare, after: v[0]) }
            size.height = high
        }
        let stage = self.stage ?? makeStage(size.width)
        window.makeFirstResponder(nil)
        if window.contentView !== stage { window.contentView = stage; window.setContentSize(size) }
        stage.show(stack, size: size, tab: game.newGift != nil ? nil : tab == .town ? 1 : 0, from: side)
        focusEntry()
    }

    private func friend(_ mood: Mood, _ side: CGFloat, onTap: (() -> Void)? = nil) -> PipView {
        let p = PipView(mood, game.wearing, side: side, onTap: onTap ?? { [app] in app.sounds.play(.pip) })
        pip = p
        return p
    }
    private func title(_ s: String) -> NSTextField { let t = text(s, 26, .bold); t.identifier = .init("title"); return t }
    /// Always something close to look forward to.
    private var nextLine: String {
        guard let g = game.nextGift else { return "\(game.sessions.count) sessions together" }
        let n = g.at - game.best
        return "\(n) more session\(n == 1 ? "" : "s") and Pip gets a \(g.title)"
    }

    // MARK: The day

    /// Pip with a small hanger at the side: a click on either opens the outfits.
    private func wardrobe(_ p: PipView) -> NSView {
        p.toolTip = "Dress Pip"
        p.setAccessibilityRole(.button)
        p.setAccessibilityLabel("Pip, opens the outfits")
        let b = PressButton(image: symbol("hanger", 12, .semibold, .secondaryLabelColor)!, round: 28) { [weak self] in self?.open(.pip) }
        b.toolTip = "Dress Pip"
        b.setAccessibilityLabel("Dress Pip")
        let v = Wardrobe(b)
        v.addSubview(p); v.addSubview(b)
        p.translatesAutoresizingMaskIntoConstraints = false
        b.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([v.heightAnchor.constraint(equalTo: p.heightAnchor), v.widthAnchor.constraint(equalTo: p.widthAnchor, constant: 72),
                                     p.centerXAnchor.constraint(equalTo: v.centerXAnchor), p.topAnchor.constraint(equalTo: v.topAnchor),
                                     b.trailingAnchor.constraint(equalTo: v.trailingAnchor), b.bottomAnchor.constraint(equalTo: v.bottomAnchor, constant: -4)])
        v.identifier = .init("pip")
        return v
    }

    /// There is a small line under the headline.
    private var said = false
    private func todayPage() -> [NSView] {
        let done = game.today.count, left = game.size.rawValue - done
        let words = left <= 0 ? "Done for today" : done == 0 ? game.greeting : left == 1 ? "One to go" : "\(left) to go"
        let street = StreetView(game.today, plots: max(0, left), prize: left <= 0 ? game.size.prize : nil, width: Self.width, snowy: game.holiday == .christmas,
                                present: game.nextGift.map { done + $0.at - game.best - 1 })
        street.onRemove = { [weak self] s in
            self?.app.sounds.play(.tap)
            self?.game.remove(s)
            self?.undo = { self?.game.putBack(s) }
            self?.changed()
        }
        self.street = street

        let sizes = BubbleButton("\(game.size.title) day ▾", filled: false) { [weak self] in self?.pickSize() }
        sizes.setAccessibilityLabel("Size of the day: \(game.size.title), \(game.size.rawValue) sessions")
        self.sizes = sizes

        let minutes = game.onBreak ? Game.rest : app.model.lastDuration >= Game.shortest ? app.model.lastDuration : 1500
        let line = note.map { noteSeen = true; return text($0, 13, .medium, .secondaryLabelColor) } ?? deadlineLine()
        said = line != nil
        var parts: [NSView] = [wardrobe(friend(mood, 104) { [weak self] in self?.open(.pip) }), title(words)] + (line.map { [$0] } ?? [])
        if state != "none", !renewing {
            let line = text(self.left, 20, .semibold)
            timeLine = line
            let go = BubbleButton(app.model.running ? "Pause" : "Resume") { [weak self] in self?.app.togglePause() }
            let new = BubbleButton("New time", filled: false) { [weak self] in
                self?.app.sounds.play(.tap); self?.renewing = true; self?.build()
            }
            var rows = [line, go, new]
            if let aim {
                let what = text(aim, 13, .medium, .secondaryLabelColor)
                what.lineBreakMode = .byTruncatingTail
                what.widthAnchor.constraint(lessThanOrEqualToConstant: 320).isActive = true
                rows = [what, line, BubbleButton("Did it") { [weak self] in self?.app.reached() },
                        BubbleButton(app.model.running ? "Pause" : "Resume", filled: false) { [weak self] in self?.app.togglePause() }]
            }
            let both = NSStackView(views: rows)
            both.orientation = .vertical
            both.spacing = 8
            parts.append(both)
        } else {
            let e = TimeEntry(app: app, typed: typed, usual: minutes) { [weak self] in self?.window?.close() }
            e.onType = { [weak self] in self?.typed = $0 }
            entry = e
            parts.append(e)
        }
        var low: [NSView] = [sizes]
        if undo != nil { low = [text("Removed", 13, .medium, .secondaryLabelColor), BubbleButton("Undo", filled: false) { [weak self] in self?.putBack() }] }
        else if offersLogin {
            low = [text("Open when you log in?", 13, .medium, .secondaryLabelColor), BubbleButton("Yes", filled: false) { [weak self] in self?.login(true) },
                   BubbleButton("No", filled: false) { [weak self] in self?.login(false) }]
        }
        else if offersFocus {
            low = [text("If you drift to YouTube, should Pip ask?", 13, .medium, .secondaryLabelColor), BubbleButton("Yes", filled: false) { [weak self] in self?.keep(true) },
                   BubbleButton("No", filled: false) { [weak self] in self?.keep(false) }]
        }
        let bottom = NSStackView(views: low)
        bottom.spacing = 10
        return parts + [labels(), street, bottom]
    }

    // MARK: What it is all for

    private var dating = false
    /// The next big thing, if there is one. Click it for the others.
    private func deadlineLine() -> NSView? {
        if dating, let window {
            let f = NSTextField()
            f.placeholderString = "Superday Jan 14, final in 3 days"
            f.font = .systemFont(ofSize: 13)
            f.bezelStyle = .roundedBezel
            f.alignment = .center
            f.delegate = self
            f.identifier = .init("deadline")
            f.setAccessibilityLabel("Deadline")
            f.widthAnchor.constraint(equalToConstant: 250).isActive = true
            DispatchQueue.main.async { if f.window != nil { window.invited = true; window.makeKey(); window.makeFirstResponder(f) } }
            return f
        }
        guard let d = app.deadlines.next(for: game.label.name) else { return nil }
        let b = BubbleButton(app.deadlines.line(d) + " ▾", filled: false) { [weak self] in
            guard let self, let b = due else { return }
            deadlineMenu.popUp(positioning: nil, at: NSPoint(x: 0, y: b.isFlipped ? b.bounds.height : 0), in: b)
        }
        b.setAccessibilityLabel(app.deadlines.line(d))
        due = b
        return b
    }
    private weak var due: NSView?
    var deadlineMenu: NSMenu {
        let m = NSMenu(), all = app.deadlines
        for d in all.coming {
            let i = NSMenuItem(title: all.line(d), action: nil, keyEquivalent: ""), sub = NSMenu()
            sub.addItem(ActionItem("Remove") { [weak self] in
                self?.app.sounds.play(.tap)
                all.remove(d)
                self?.undo = { all.add(d) }
                self?.changed()
            })
            i.submenu = sub
            m.addItem(i)
        }
        m.addItem(.separator())
        m.addItem(ActionItem("Add another…") { [weak self] in self?.app.sounds.play(.tap); self?.dating = true; self?.build() })
        for i in calendarItems { m.addItem(i) }
        return m
    }
    /// Deadlines already in the Mac's calendar, once it may look.
    private var calendarItems: [NSMenuItem] {
        let all = app.deadlines
        guard Deadlines.allowed else {
            return [ActionItem(Deadlines.refused ? "Allow my calendar…" : "Find some in my calendar…") { [weak self] in
                if Deadlines.refused { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")!); return }
                all.ask { ok in if ok { self?.pickFromCalendar() } }
            }]
        }
        return [ActionItem("Find some in my calendar…") { [weak self] in self?.pickFromCalendar() }]
    }
    private func pickFromCalendar() {
        guard let view = due ?? stage else { return }
        let m = NSMenu(), found = app.deadlines.found(label: game.label.name)
        if found.isEmpty {
            let none = NSMenuItem(title: "Nothing in the next 90 days sounds like a deadline", action: nil, keyEquivalent: ""); none.isEnabled = false
            m.addItem(none)
            m.addItem(ActionItem("Add a Google account to this Mac…") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Internet-Accounts-Settings.extension")!) })
        }
        for d in found { m.addItem(ActionItem("\(d.title), \(app.deadlines.when(d))") { [weak self] in self?.app.deadlines.add(d); self?.app.sounds.play(.tap); self?.changed() }) }
        m.popUp(positioning: nil, at: NSPoint(x: 0, y: view.bounds.height), in: view)
    }

    // MARK: The town

    private func townPage() -> [NSView] {
        // Under the island, only what the week was like.
        let low = NSStackView(views: goalRow() + [week()])
        low.orientation = .vertical
        low.spacing = 14
        let things = game.town, size = NSSize(width: Self.width + 60 - 24, height: max(330, high - 48 - 20 - low.fittingSize.height - 24))
        var next: (String, Double)?
        if state != "none", !game.onBreak { next = (game.label.icon, app.model.total) }
        let new = max(0, things.count - app.defaults.integer(forKey: "town.seen"))
        app.defaults.set(things.count, forKey: "town.seen")
        let v = TownScene(things, best: game.best, size: size, weather: Weather(holiday: game.holiday), pip: Icon.fit(150, "pip " + mood.rawValue + game.wearing.joined(separator: "+")) { [game, mood] in Pip.picture(mood, game.wearing) },
                          rising: next.map { (icon: $0.0, seconds: $0.1) }, fresh: new, glad: game.goalMet)
        v.words = { [weak self] s in
            let goal = self?.app.aims.records.last { abs($0.at.timeIntervalSince(s.at)) < 5 }?.text
            return (goal ?? s.label, (goal == nil ? "" : s.label + ", ") + "\(max(1, Int((s.seconds / 60).rounded()))) min, " + s.at.formatted(.dateTime.month().day()))
        }
        v.onTap = { [weak self] in self?.app.sounds.play($0) }
        if new > 0, TownScene.moves { app.sounds.play(.land, after: 0.62) }
        town = v
        moveOn()
        let n = game.sessions.count, hours = game.sessions.reduce(0) { $0 + $1.seconds } / 3600
        let words = n == 0 ? things.isEmpty ? "Your first session builds the first home" : "Your first session builds the next one" : "\(n) built in " + (hours < 1 ? "\(Int((hours * 60).rounded())) minutes" : String(format: hours < 10 ? "%.1f hours" : "%.0f hours", hours))
        let ink = v.ink, name = text(game.townName, 24, .bold, ink), line = text(words, 12, .semibold, ink.withAlphaComponent(0.8))
        var lines = [name, line]
        if n > 0, let e = Extra.all.first(where: { $0.at > game.best }) { lines.append(text("\(e.words.prefix(1).uppercased() + e.words.dropFirst()) in \(e.at - game.best) more", 12, .medium, ink.withAlphaComponent(0.6))) }
        let sign = NSStackView(views: lines)
        sign.orientation = .vertical
        sign.alignment = .leading
        sign.spacing = 1
        sign.translatesAutoresizingMaskIntoConstraints = false
        v.addSubview(sign)
        NSLayoutConstraint.activate([sign.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: 20), sign.topAnchor.constraint(equalTo: v.topAnchor, constant: 14)])
        return [v, low]
    }
    /// What is going up while you work rises with the time.
    private func moveOn() { if app.model.total > 0 { town?.progress(1 - app.model.remaining / app.model.total) } }

    private func goalRow() -> [NSView] {
        let tries = app.aims.records.count, reached = app.aims.finished
        if tries > 0 {
            let row = NSStackView(views: [text("\(reached) of \(tries) goal\(tries == 1 ? "" : "s") finished", 15, .semibold), NSView(), text(app.aims.paceWords, 12, .medium, .secondaryLabelColor)])
            row.widthAnchor.constraint(equalToConstant: Self.width - 24).isActive = true
            return [row]
        }
        return []
    }

    // MARK: Pip

    private func pipPage() -> [NSView] {
        let tiles: [NSView] = game.gifts.map { g in
            GiftTile(g, has: game.has(g), on: game.wearing.contains(g.id)) { [weak self] in
                guard let self, game.has(g) else { self?.app.sounds.play(.reject); return }
                game.wear(g, !game.wearing.contains(g.id))
                app.dressPip()
                app.sounds.play(g == .santa && game.wearing.contains(g.id) ? .jingle : .tap)
                build()
                pip?.hop()
            }
        }
        let from = game.gifts.last { $0.at <= game.best }?.at ?? 0
        let bar = Bar(game.nextGift.map { CGFloat(game.best - from) / CGFloat($0.at - from) } ?? 1)
        return [friend(game.best == 0 ? .happy : .cheer, 190), title("Pip"), text(nextLine, 13, .medium, .secondaryLabelColor), bar, ToneDot.row(app) { [weak self] in self?.build(); self?.pip?.hop() }, FlowView(tiles, width: Self.width, line: GiftTile.side.height, gap: 4),
                BubbleButton("Done") { [weak self] in self?.open(.today) }]
    }

    /// Shown once, right after the session that earned it.
    private func giftPage(_ g: Gift) -> [NSView] {
        [friend(.cheer, 250), title(g == .gold ? "Pip turned gold!" : "Pip got a \(g.title)!"),
         text(nextLine, 13, .medium, .secondaryLabelColor),
         BubbleButton("Love it") { [weak self] in self?.game.newGift = nil; self?.app.sounds.play(.gift); self?.tab = .today; self?.build(from: 1) }]
    }

    /// A row of icons with names underneath. The one in use is underlined.
    private func labels() -> NSView {
        var tabs: [NSView] = game.labels.map { l in
            let t = LabelTab(l.name, icon: l.icon, on: !game.onBreak && l == game.label) { [weak self] in self?.choose(l) }
            if game.labels.count > 1 {
                t.menu = NSMenu()
                t.menu!.addItem(ActionItem("Remove “\(l.name)”") { [weak self] in
                    guard let self, let i = game.labels.firstIndex(of: l) else { return }
                    app.sounds.play(.tap)
                    game.removeLabel(l)
                    undo = { [weak self] in self?.game.putBack(l, at: i) }
                    changed()
                })
            }
            return t
        }
        tabs.append(LabelTab("Break", icon: "cup", on: game.onBreak) { [weak self] in
            guard let self else { return }
            game.onBreak.toggle(); app.sounds.play(.tap); changed()
        })
        if adding, let window {
            let f = NSTextField()
            f.placeholderString = "Name it"
            f.font = .systemFont(ofSize: 12)
            f.bezelStyle = .roundedBezel
            f.delegate = self
            f.setAccessibilityLabel("New label")
            f.setFrameSize(NSSize(width: 84, height: 24))
            tabs.append(f)
            DispatchQueue.main.async { window.invited = true; window.makeKey(); window.makeFirstResponder(f) }
        } else if game.labels.count < 8 {
            tabs.append(LabelTab("Add", icon: nil, on: false) { [weak self] in self?.app.sounds.play(.tap); self?.adding = true; self?.build() })
        }
        return FlowView(tabs, width: Self.width, line: LabelTab.height, gap: 3)
    }

    private func week() -> NSView {
        let letters = DateFormatter()
        letters.dateFormat = "EEEEE"
        let shown = game.week(back: weekBack)
        var days: [NSView] = shown.enumerated().map { i, d in
            let v = DayDot(letters.string(from: d.date), d.mark, today: i == 6 && weekBack == 0) { [weak self] v in self?.tell(d.date, from: v) }
            v.setAccessibilityLabel(d.date.formatted(.dateTime.weekday(.wide)) + (d.mark == .met ? ", all sessions done" : d.mark == .some ? ", some sessions" : ", no sessions"))
            return v
        }
        // Further back, as far as there is something to see.
        if let first = game.sessions.first?.at, let start = shown.first?.date, first < start { days.insert(arrow("chevron.left", "Week before") { [weak self] in self?.turn(1) }, at: 0) }
        if weekBack > 0 { days.append(arrow("chevron.right", "Week after") { [weak self] in self?.turn(-1) }) }
        let dots = NSStackView(views: days)
        dots.spacing = 6
        let streak = game.streak
        let words = streak == 1 ? "1 day streak" : streak > 1 ? "\(streak) day streak" : "This week"
        let range = shown.first.map { $0.date.formatted(.dateTime.month().day()) + " to " + shown.last!.date.formatted(.dateTime.month().day()) } ?? ""
        let row = NSStackView(views: [text(weekBack == 0 ? words : range, 15, .semibold), NSView(), dots])
        row.widthAnchor.constraint(equalToConstant: Self.width - 24).isActive = true
        return row
    }

    private func arrow(_ name: String, _ what: String, _ run: @escaping () -> Void) -> NSView {
        let b = PressButton(image: symbol(name, 10, .semibold, .tertiaryLabelColor)!, run)
        b.setAccessibilityLabel(what)
        return b
    }

    private func text(_ s: String, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor = .labelColor) -> NSTextField {
        let l = NSTextField(labelWithString: s)
        l.font = roundedFont(size, weight)
        l.textColor = color
        if size > 20 { l.heightAnchor.constraint(equalToConstant: size * 1.4).isActive = true }
        return l
    }

    // MARK: Looking back

    /// One line said instead of the usual one, until the window has been closed or a new time started.
    var note: String? { didSet { noteSeen = false } }
    private var noteSeen = false
    private var undo: (() -> Void)?
    /// Brings back what was removed last.
    func putBack() {
        guard let undo else { return }
        self.undo = nil
        undo()
        app.sounds.play(.land)
        changed()
    }

    /// Asked once, after the first session.
    /// Asked once there is something to protect: after the second session, and never next to the question above.
    private var offersFocus: Bool { state == "none" && game.sessions.count > 1 && !app.focus.on && !app.defaults.bool(forKey: "askedFocus") && !dating }
    private func keep(_ yes: Bool) {
        app.sounds.play(.tap)
        app.defaults.set(true, forKey: "askedFocus")
        if yes { note = "Your Mac may ask if Pip can see which site is in front. Nothing leaves your Mac."; app.setFocus(true) }
        build()
    }
    private var offersLogin: Bool { state == "none" && !game.sessions.isEmpty && !app.defaults.bool(forKey: "askedLogin") && SMAppService.mainApp.status == .notRegistered && !dating }
    private func login(_ yes: Bool) {
        app.sounds.play(.tap)
        app.defaults.set(true, forKey: "askedLogin")
        if yes { try? SMAppService.mainApp.register(); if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() } }
        build()
    }

    private var weekBack = 0
    private func turn(_ n: Int) { weekBack = max(0, weekBack + n); app.sounds.play(.tap); build() }

    /// Everything that happened on a day: what was built, then what was set out to do.
    func story(of date: Date) -> [(icon: String, what: String, more: String)] {
        let d = game.day(date.addingTimeInterval(4 * 3600)), time = Date.FormatStyle(date: .omitted, time: .shortened)
        let built = game.sessions.filter { game.day($0.at) == d }.map { ($0.icon, $0.label, "\(max(1, Int(($0.seconds / 60).rounded()))) min, \($0.at.formatted(time))") }
        let goals = app.aims.records.filter { game.day($0.at) == d }.map { r in
            (r.done ? "flag" : "", r.text, "\(max(1, Int((r.spent / 60).rounded()))) min, " + (r.done ? "guessed \(max(1, Int((r.guess / 60).rounded())))" : "not finished"))
        }
        return (built + goals).map { (icon: $0.0, what: $0.1, more: $0.2) }
    }
    private var telling: NSPopover?
    private func tell(_ date: Date, from v: NSView) {
        app.sounds.play(.tap)
        let story = story(of: date)
        let rows: [NSView] = story.isEmpty ? [text("Nothing on this day", 13, .regular, .secondaryLabelColor)] : story.map { s in
            let i = NSImageView(image: s.icon.isEmpty ? symbol("circle.dashed", 12, .regular, .tertiaryLabelColor)! : Icon.menu(s.icon))
            i.widthAnchor.constraint(equalToConstant: 20).isActive = true
            let what = text(s.what, 13, .medium), more = text(s.more, 12, .regular, .secondaryLabelColor)
            what.lineBreakMode = .byTruncatingTail
            what.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            let row = NSStackView(views: [i, what, NSView(), more])
            row.widthAnchor.constraint(equalToConstant: 280).isActive = true
            return row
        }
        let list = NSStackView(views: [text(date.formatted(.dateTime.weekday(.wide).month().day()), 15, .semibold)] + rows)
        list.orientation = .vertical
        list.alignment = .leading
        list.spacing = 8
        list.edgeInsets = NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
        let c = NSViewController(), p = NSPopover()
        c.view = list
        p.contentViewController = c
        p.behavior = .transient
        p.animates = false
        p.show(relativeTo: v.bounds, of: v, preferredEdge: .maxY)
        telling = p
    }

    // MARK: Choosing

    private func changed() { build(); app.view.refresh() }

    func choose(_ l: Label) {
        game.onBreak = false
        game.label = l
        app.sounds.play(.tap)
        app.view.refresh()
        refresh()
    }
    @objc private func settings() {
        guard let window else { return }
        app.openSettings(over: window)
    }
    private weak var sizes: NSView?
    /// Light, medium or heavy, out of the way until you want to change it.
    private func pickSize() {
        guard let sizes else { return }
        sizeMenu.popUp(positioning: sizeMenu.items.first { $0.state == .on }, at: NSPoint(x: 0, y: sizes.isFlipped ? 0 : sizes.bounds.height), in: sizes)
    }
    var sizeMenu: NSMenu {
        let m = NSMenu()
        for d in DaySize.allCases {
            m.addItem(ActionItem("\(d.title), \(d.rawValue) sessions", on: d == game.size) { [weak self] in
                self?.game.size = d
                self?.app.sounds.play(.tap)
                let had = self?.street?.count ?? 0
                self?.changed()
                self?.street?.arrive(after: had)
            })
        }
        if app.deadlines.coming.isEmpty {
            m.addItem(.separator())
            m.addItem(ActionItem("Add a deadline…") { [weak self] in self?.app.sounds.play(.tap); self?.dating = true; self?.build() })
        }
        return m
    }
    func controlTextDidEndEditing(_ note: Notification) {
        guard let f = note.object as? NSTextField else { return }
        if f.identifier?.rawValue == "deadline" {
            guard dating else { return }
            let typed = f.stringValue
            if let d = app.deadlines.read(typed, label: game.label.name) { app.deadlines.add(d); app.sounds.play(.land) }
            else if !typed.isEmpty { app.sounds.play(.reject) }
            // Something without a date in it stays, to be finished.
            if !typed.isEmpty, app.deadlines.read(typed, label: "") == nil { f.placeholderString = "When? Like “Jan 14” or “in 3 days”"; f.stringValue = ""; return }
            dating = false
            DispatchQueue.main.async { [weak self] in self?.changed() }
            return
        }
        guard adding else { return }
        adding = false
        let name = f.stringValue
        if !name.isEmpty { game.onBreak = false; game.addLabel(name); app.sounds.play(.tap) }
        DispatchQueue.main.async { [weak self] in self?.changed() }
    }
}

/// Type any time and press Return. Says what it understood underneath.
final class TimeEntry: NSView, NSTextFieldDelegate {
    let field = NSTextField()
    var onType: (String) -> Void = { _ in }
    private let app: AppDelegate, usual: Double, done: () -> Void
    private let note = NSTextField(labelWithString: "")

    init(app: AppDelegate, typed: String, usual: Double, done: @escaping () -> Void) {
        self.app = app; self.usual = usual; self.done = done
        super.init(frame: .zero)
        field.stringValue = typed
        field.placeholderString = spoken(usual)
        field.font = roundedFont(19, .semibold)
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.delegate = self
        field.setAccessibilityLabel("Time")
        field.toolTip = "A time, or something to finish, like “25 outline the essay”"
        note.font = .systemFont(ofSize: 12)
        note.textColor = .secondaryLabelColor
        note.alignment = .center
        let go = BubbleButton("Start") { [weak self] in self?.submit() }
        for v in [field, go, note] { v.translatesAutoresizingMaskIntoConstraints = false; addSubview(v) }
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 320), heightAnchor.constraint(equalToConstant: 74),
            go.topAnchor.constraint(equalTo: topAnchor, constant: 4), go.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            field.centerYAnchor.constraint(equalTo: go.centerYAnchor), field.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 22),
            field.trailingAnchor.constraint(equalTo: go.leadingAnchor, constant: -8),
            note.bottomAnchor.constraint(equalTo: bottomAnchor), note.leadingAnchor.constraint(equalTo: leadingAnchor), note.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
        explain()
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.labelColor.withAlphaComponent(0.06).setFill()
        NSBezierPath(roundedRect: NSRect(x: 0, y: bounds.height - 52, width: bounds.width, height: 52), xRadius: 26, yRadius: 26).fill()
    }
    private func explain() {
        let words = app.explain(field.stringValue).0
        note.stringValue = words
        // Knowing your own pace is half of not getting stuck.
        if let (time, _) = splitAim(field.stringValue, app.game), let r = understand(time), let more = app.aims.likely(r.seconds) {
            note.stringValue = "Things usually take you longer. \(spoken(more)) is more like it"
        }
    }
    func submit() {
        let text = field.stringValue
        if text.trimmingCharacters(in: .whitespaces).isEmpty { done(); app.startTimer(usual) }
        else if app.explains(text) { done(); app.begin(text) }
        else { app.sounds.play(.reject); field.currentEditor()?.selectAll(nil) }
    }
    func controlTextDidChange(_ note: Notification) { onType(field.stringValue); explain() }
    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        switch command {
        case #selector(insertNewline(_:)): submit()
        case #selector(cancelOperation(_:)): done()
        default: return false
        }
        return true
    }
}

/// Rows of grass tiles. Finished sessions stand on theirs; the rest are waiting.
final class StreetView: NSView {
    var onRemove: (Session) -> Void = { _ in }
    private var buildings: [NSView] = [], plots: [NSView] = []
    var count: Int { plots.count }
    /// New plots pop up after the ones that were there.
    func arrive(after n: Int) {
        guard Feel.on, n < plots.count else { return }
        for (i, p) in plots[n...].enumerated() { bounce(p, from: -12, delay: Double(i) * 0.05) }
        Feel.enter(Array(plots[n...]), step: 0.05, rise: 0)
    }

    init(_ sessions: [Session], plots: Int, prize: String?, width: CGFloat, oneRow: Bool = false, snowy: Bool = false, present: Int? = nil) {
        let built = Array(sessions.suffix(prize == nil ? 12 : 11))
        let count = built.count + plots + (prize == nil ? 0 : 1)
        // Up to five in one row, then two or three rows of the same length.
        let rows = count <= 5 || oneRow ? 1 : count <= 8 ? 2 : 3, columns = Int((Double(count) / Double(rows)).rounded(.up))
        let side = min(oneRow ? 92 : count <= 2 ? 150 : 128, width / CGFloat(columns)), step = side * 0.72
        // Nothing built yet, so no room is needed above the grass.
        let height = (built.isEmpty ? side * 0.62 : side) + step * CGFloat(rows - 1)
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: height))
        widthAnchor.constraint(equalToConstant: width).isActive = true
        heightAnchor.constraint(equalToConstant: height).isActive = true
        for i in 0..<count {
            let row = i / columns, inRow = min(columns, count - row * columns)
            let spot = NSRect(x: (width - side * CGFloat(inRow)) / 2 + side * CGFloat(i % columns), y: step * CGFloat(rows - 1 - row), width: side, height: side)
            let ground = Picture("plot", spot, false, faint: i >= count - plots - (prize == nil ? 0 : 1) && prize == nil)
            addSubview(ground)
            self.plots.append(ground)
            if i == present, i >= built.count { // the session that earns the next present
                let box = Picture("present", spot, false, faint: true)
                box.toolTip = "A present for Pip"
                addSubview(box)
            }
            guard i < built.count || prize != nil else { continue }
            let v = Picture(i < built.count ? built[i].icon : prize!, spot, snowy, grounded: true)
            if i < built.count {
                let s = built[i]
                v.toolTip = "\(s.label), \(spoken((s.seconds / 60).rounded() * 60)), \(s.at.formatted(date: .omitted, time: .shortened))"
                v.menu = NSMenu()
                v.menu!.addItem(ActionItem("Remove this session") { [weak self] in self?.onRemove(s) })
            }
            addSubview(v)
            if i < built.count, built[i].flag { addSubview(Picture("flag", spot, snowy)) }
            buildings.append(v)
        }
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("\(built.count) built, \(plots) to go")
    }
    required init?(coder: NSCoder) { fatalError() }

    /// The newest building lands with a small bounce. When the goal is met, each one hops in turn.
    func celebrate(all: Bool) {
        tick()
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        if !all { buildings.last.map { bounce($0, from: 34, delay: 0) }; return }
        for (i, b) in buildings.enumerated() { bounce(b, from: i == buildings.count - 1 ? 34 : 10, delay: Double(i) * 0.06) }
    }

    private func bounce(_ v: NSView, from height: CGFloat, delay: Double) {
        guard let layer = v.layer else { return }
        let a = CASpringAnimation(keyPath: "transform.translation.y")
        a.fromValue = isFlipped ? -height : height
        a.toValue = 0
        a.stiffness = 320; a.damping = 13; a.mass = 0.8
        a.duration = min(a.settlingDuration, 0.8)
        a.beginTime = CACurrentMediaTime() + delay
        a.fillMode = .backwards
        layer.add(a, forKey: "land")
    }

    private final class Picture: NSView {
        private let image: NSImage, faint: Bool, grounded: Bool
        init(_ name: String, _ frame: NSRect, _ snowy: Bool, faint: Bool = false, grounded: Bool = false) {
            let snow = snowy ? TownArt.image(name, .snowyDay) : nil
            image = snow.map { i in Icon.fit(frame.width, "snowy " + name) { NSImage(cgImage: i, size: NSSize(width: i.width, height: i.height)) } } ?? Icon.at(frame.width, name)
            self.faint = faint
            self.grounded = grounded
            super.init(frame: frame)
            wantsLayer = true
        }
        required init?(coder: NSCoder) { fatalError() }
        override func draw(_ dirtyRect: NSRect) {
            if grounded { // a soft shadow where it meets the grass
                let w = bounds.width, r = NSRect(x: w * 0.2, y: w * 0.1, width: w * 0.62, height: w * 0.3)
                NSGraphicsContext.saveGraphicsState()
                let t = NSAffineTransform()
                t.translateX(by: r.midX, yBy: r.midY); t.scaleX(by: 1, yBy: r.height / r.width); t.concat()
                NSGradient(colors: [NSColor(white: 0.1, alpha: 0.3), NSColor(white: 0.1, alpha: 0)])!
                    .draw(fromCenter: .zero, radius: 0, toCenter: .zero, radius: r.width / 2, options: [])
                NSGraphicsContext.restoreGraphicsState()
            }
            image.draw(in: bounds, alpha: faint ? 0.8 : 1)
        }
    }
}

/// Pip's corner of the page. The hanger shows when you come near.
private final class Wardrobe: NSView {
    private let hanger: NSView
    init(_ hanger: NSView) {
        self.hanger = hanger
        super.init(frame: .zero)
        hanger.alphaValue = 0
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }
    required init?(coder: NSCoder) { fatalError() }
    private func show(_ a: CGFloat) { NSAnimationContext.runAnimationGroup { $0.duration = 0.16; hanger.animator().alphaValue = a } }
    override func mouseEntered(with event: NSEvent) { show(1) }
    override func mouseExited(with event: NSEvent) { show(0) }
}

/// One day of the week: a letter over a dot.
private final class DayDot: NSView {
    private let letter: String, mark: Game.Mark, today: Bool, press: (NSView) -> Void
    init(_ letter: String, _ mark: Game.Mark, today: Bool, press: @escaping (NSView) -> Void) {
        self.press = press
        self.letter = letter; self.mark = mark; self.today = today
        super.init(frame: .zero)
        widthAnchor.constraint(equalToConstant: 16).isActive = true
        heightAnchor.constraint(equalToConstant: 28).isActive = true
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        toolTip = "See this day"
    }
    required init?(coder: NSCoder) { fatalError() }
    override func accessibilityPerformPress() -> Bool { press(self); return true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { tick(); press(self) }
    override func draw(_ dirtyRect: NSRect) {
        let s = NSAttributedString(string: letter, attributes: [
            .font: roundedFont(10, today ? .bold : .medium), .foregroundColor: today ? NSColor.labelColor : .tertiaryLabelColor])
        s.draw(at: NSPoint(x: 8 - s.size().width / 2, y: 15))
        (mark == .met ? coral : mark == .some ? coral.withAlphaComponent(0.35) : NSColor.quaternaryLabelColor).setFill()
        NSBezierPath(ovalIn: NSRect(x: 4, y: 3, width: 8, height: 8)).fill()
    }
}

/// A bare picture that does something.
final class PressButton: SoftButton {
    override var swell: CGFloat { 1.1 }
    private let press: () -> Void
    private let round: CGFloat
    /// `round` is the size of the soft circle behind it, if it has one.
    init(image: NSImage, round: CGFloat = 0, _ press: @escaping () -> Void) {
        self.press = press
        self.round = round
        super.init(frame: .zero)
        self.image = image
        isBordered = false
        focusRingType = .none
        refusesFirstResponder = true
        target = self
        action = #selector(fire)
        widthAnchor.constraint(equalToConstant: max(14, round)).isActive = true
        heightAnchor.constraint(equalToConstant: 28).isActive = true
    }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ dirtyRect: NSRect) {
        if round > 0 { NSColor.labelColor.withAlphaComponent(isHighlighted ? 0.13 : 0.07).setFill(); NSBezierPath(ovalIn: NSRect(x: bounds.midX - round / 2, y: bounds.midY - round / 2, width: round, height: round)).fill() }
        super.draw(dirtyRect)
    }
    @objc private func fire() { tick(); press() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
}

/// An icon with its name below, underlined when chosen.
final class LabelTab: SoftButton {
    static let height: CGFloat = 70
    private let line = CALayer()
    /// Where the line was, so that it can glide over from there.
    private static var was: (mid: CGPoint, wide: CGFloat)?
    static func forgetLine() { was = nil }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard on, window != nil else { return }
        let now = (mid: CGPoint(x: frame.midX, y: frame.minY), wide: words.size().width)
        defer { Self.was = now }
        guard Feel.on, let was = Self.was, was.mid != now.mid, let layer else { return }
        let a = CASpringAnimation(keyPath: "position"), b = CASpringAnimation(keyPath: "bounds.size.width")
        a.fromValue = NSValue(point: NSPoint(x: bounds.midX + was.mid.x - now.mid.x, y: 2 + was.mid.y - now.mid.y)); a.toValue = NSValue(point: NSPoint(x: bounds.midX, y: 2))
        b.fromValue = was.wide; b.toValue = now.wide
        for s in [a, b] { s.stiffness = 420; s.damping = 32; s.mass = 1; s.duration = min(s.settlingDuration, 0.6); line.add(s, forKey: s.keyPath) }
        layer.zPosition = 1
        squeeze(0.9); squeeze(1)
    }
    private let press: () -> Void, on: Bool, icon: String?

    init(_ title: String, icon: String?, on: Bool, press: @escaping () -> Void) {
        self.press = press
        self.on = on
        self.icon = icon
        super.init(frame: .zero)
        self.title = title
        isBordered = false
        focusRingType = .none
        target = self
        action = #selector(fire)
        setFrameSize(NSSize(width: max(56, ceil(words.size().width) + 10), height: Self.height))
        setAccessibilityValue(on ? "chosen" : "")
        if icon == nil { setAccessibilityLabel("Add a label") }
        if on { layer!.addSublayer(line) }
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func fire() { tick(); press() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override var isFlipped: Bool { false }
    private var words: NSAttributedString {
        NSAttributedString(string: title, attributes: [
            .font: NSFont.systemFont(ofSize: 11, weight: on ? .semibold : .regular), .foregroundColor: on ? NSColor.labelColor : .secondaryLabelColor])
    }
    override func draw(_ dirtyRect: NSRect) {
        let side: CGFloat = isHighlighted ? 34 : 38, r = NSRect(x: (bounds.width - side) / 2, y: 26 + (38 - side) / 2, width: side, height: side)
        if let icon { Icon.at(38, icon, small: true).draw(in: r, alpha: on || isHighlighted ? 1 : 0.6) }
        else if let plus = symbol("plus", 15, .medium, .secondaryLabelColor) {
            NSColor.quaternaryLabelColor.setStroke()
            let ring = NSBezierPath(ovalIn: r.insetBy(dx: 4, dy: 4)); ring.lineWidth = 1; ring.stroke()
            plus.draw(in: NSRect(x: r.midX - plus.size.width / 2, y: r.midY - plus.size.height / 2, width: plus.size.width, height: plus.size.height))
        }
        let w = words
        w.draw(at: NSPoint(x: (bounds.width - w.size().width) / 2, y: 8))
        if on {
            CATransaction.begin(); CATransaction.setDisableActions(true)
            let wide = w.size().width
            line.frame = CGRect(x: (bounds.width - wide) / 2, y: 1, width: wide, height: 2)
            line.cornerRadius = 1
            line.backgroundColor = NSColor.labelColor.cgColor
            CATransaction.commit()
        }
    }
}

/// Centred rows that wrap.
final class FlowView: NSView {
    init(_ views: [NSView], width: CGFloat, line: CGFloat, gap: CGFloat) {
        var rows: [[NSView]] = [[]], used: CGFloat = 0
        for v in views {
            if used + v.frame.width > width, !rows[rows.count - 1].isEmpty { rows.append([]); used = 0 }
            rows[rows.count - 1].append(v)
            used += v.frame.width + gap
        }
        let height = CGFloat(rows.count) * (line + gap) - gap
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: height))
        for (i, row) in rows.enumerated() {
            var x = (width - row.reduce(-gap) { $0 + $1.frame.width + gap }) / 2
            for v in row {
                v.setFrameOrigin(NSPoint(x: x.rounded(), y: height - CGFloat(i) * (line + gap) - line + (line - v.frame.height) / 2))
                addSubview(v)
                x += v.frame.width + gap
            }
        }
        widthAnchor.constraint(equalToConstant: width).isActive = true
        heightAnchor.constraint(equalToConstant: height).isActive = true
    }
    required init?(coder: NSCoder) { fatalError() }
}

/// One of the words at the top of the window.
final class TextTab: NSButton {
    private let press: () -> Void
    /// The pill behind it is drawn by the stage, which slides it from tab to tab.
    var on = false {
        didSet {
            guard on != oldValue else { return }
            setAccessibilityValue(on ? "chosen" : "")
            needsDisplay = true
        }
    }
    init(_ title: String, press: @escaping () -> Void) {
        self.press = press
        super.init(frame: .zero)
        self.title = title
        isBordered = false
        focusRingType = .none
        refusesFirstResponder = true
        target = self
        action = #selector(fire)
        setAccessibilityValue("")
    }
    override var fittingSize: NSSize { NSSize(width: ceil(words.size().width) + 26, height: 28) }
    /// The tab answers on the way down, not when the finger lifts.
    override func mouseDown(with event: NSEvent) { fire() }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func fire() { tick(); press() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    private var words: NSAttributedString {
        NSAttributedString(string: title, attributes: [.font: roundedFont(13, .semibold), .foregroundColor: on ? NSColor.labelColor : .secondaryLabelColor])
    }
    override func draw(_ dirtyRect: NSRect) {
        let w = words, s = w.size()
        w.draw(at: NSPoint(x: (bounds.width - s.width) / 2, y: (bounds.height - s.height) / 2))
    }
}

/// How close the next present is.
final class Bar: NSView {
    private let fraction: CGFloat
    init(_ fraction: CGFloat) {
        self.fraction = fraction
        super.init(frame: .zero)
        widthAnchor.constraint(equalToConstant: 220).isActive = true
        heightAnchor.constraint(equalToConstant: 8).isActive = true
    }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.labelColor.withAlphaComponent(0.08).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 4, yRadius: 4).fill()
        guard fraction > 0 else { return }
        coral.setFill()
        NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: max(8, bounds.width * fraction), height: 8), xRadius: 4, yRadius: 4).fill()
    }
}

/// Something for Pip to wear. Until it is earned, it is a pale shape with the number of sessions it takes.
final class GiftTile: SoftButton {
    override var swell: CGFloat { has ? 1.09 : 1 }
    static let side = NSSize(width: 60, height: 66)
    private let gift: Gift, has: Bool, on: Bool, press: () -> Void
    init(_ gift: Gift, has: Bool, on: Bool, press: @escaping () -> Void) {
        self.gift = gift; self.has = has; self.on = on; self.press = press
        super.init(frame: NSRect(origin: .zero, size: Self.side))
        title = gift.title
        isBordered = false
        focusRingType = .none
        target = self
        action = #selector(fire)
        toolTip = has ? gift.title.prefix(1).uppercased() + gift.title.dropFirst() : "After \(gift.at) session\(gift.at == 1 ? "" : "s")"
        setAccessibilityLabel(has ? "\(gift.title), \(on ? "wearing" : "not wearing")" : "\(gift.title), after \(gift.at) sessions")
        widthAnchor.constraint(equalToConstant: Self.side.width).isActive = true
        heightAnchor.constraint(equalToConstant: Self.side.height).isActive = true
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func fire() { tick(); press() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override var isFlipped: Bool { false }

    private static var shapes: [String: NSImage] = [:]
    /// The same drawing with all its colour taken out.
    private static func shape(_ name: String) -> NSImage {
        if let s = shapes[name] { return s }
        let i = Icon.small(name), s = NSImage(size: i.size)
        s.lockFocus()
        i.draw(in: NSRect(origin: .zero, size: i.size))
        NSColor.gray.set()
        NSRect(origin: .zero, size: i.size).fill(using: .sourceAtop)
        s.unlockFocus()
        shapes[name] = s
        return s
    }
    override func draw(_ dirtyRect: NSRect) {
        if on || isHighlighted { coral.withAlphaComponent(0.13).setFill(); NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 16, yRadius: 16).fill() }
        let name = gift == .gold ? "gold-happy" : "wear-" + gift.id, size: CGFloat = has ? 42 : 32
        let r = NSRect(x: (bounds.width - size) / 2, y: has ? (bounds.height - size) / 2 : 24, width: size, height: size)
        if has { Icon.at(size, name, small: true).draw(in: r, alpha: 1); return }
        Self.shape(name).draw(in: r, alpha: 0.22)
        let a = NSAttributedString(string: "\(gift.at)", attributes: [.font: roundedFont(11, .semibold), .foregroundColor: NSColor.tertiaryLabelColor])
        a.draw(at: NSPoint(x: (bounds.width - a.size().width) / 2, y: 7))
    }
}

import AppKit

/// The home window. Today has one plot for each session you want to do and a building for each you finished;
/// Town has everything you ever built, and Pip has the presents.
final class Today: NSObject, NSTextFieldDelegate {
    private unowned let app: AppDelegate
    private(set) var window: QuietWindow?
    private var street: StreetView?
    private var game: Game { app.game }
    private var adding = false
    /// The building picked for the label being added. Until then the name picks one.
    private var newIcon: String?
    private weak var newPick: BuildingPicker?
    /// The kind of work, or the town, getting another name.
    private var renaming: Label?, naming = false
    private var asking: Bool { adding || dating || naming || renaming != nil }
    /// The card on the page now, if one is.
    private(set) var card: Postcard?
    private var later: Postcard?
    /// The session that finished the day has just come in.
    private var justDone = false
    private var entry: TimeEntry?
    private var typed = ""
    /// The window is closing because a timer is about to start.
    private var starting = false
    private var timeLine: NSTextField?
    private var shownState = ""
    private var state: String { app.model.hasTimer && !app.model.finished ? app.model.running ? "running" : app.model.held ? "held" : "paused" : "none" }
    /// Everything the page depends on that the clock can change.
    private var shown: String { state + (state != "none" && app.resting ? " rest" : "") + (aim ?? "") }

    init(app: AppDelegate) { self.app = app }

    /// `built` drops the newest building into place; meeting the goal makes the whole street hop.
    func show(takeFocus: Bool, built: Bool = false, said: Bool = false) {
        let w = window ?? QuietWindow()
        window = w
        w.onClosed = { [weak self] in
            guard let self, !starting else { return }
            app.dropPlan()
            if !app.model.hasTimer { game.onBreak = false } // a break nobody started is not waiting there tomorrow
        }
        adding = false; dating = false; naming = false; renaming = nil
        // A card that came while the window was open stays up, and something finished only puts it off.
        if w.isVisible, built { later = card ?? later }
        if !w.isVisible || built { card = nil }
        app.dropPlan()
        if !w.isVisible || built { reading = .no; unwrapping = false }
        justDone = built && game.today.count == game.size.rawValue
        if !w.isVisible { typed = ""; undo = nil; weekBack = 0; if noteSeen || recordDay != nil && recordDay != game.day(game.now()) { note = nil }; tab = .today; if gotSeen == game.got { game.got = [] } }
        if built {
            tab = .today
            // Said once, when it happens, here or on the timer. What the app has to say goes first.
            if !said, note == nil, let last = game.sessions.last, let r = game.record(last) { say(record: r) }
        } else {
            game.came = false
            if state == "none", !w.isVisible { card = later ?? game.newPostcard(); later = nil } // the first open of a new month
        }
        build()
        let opens = !w.isVisible
        w.present(takeFocus: takeFocus)
        if opens, let sheet = stage?.sheet { Feel.enter((sheet.subviews.first as? NSStackView)?.views ?? []); pip?.pop() }
        if takeFocus { focusEntry() }
        let weather = game.weather
        TownArt.warm(TownScene.names(game.town, weather), weather)
        if built {
            street?.celebrate(all: game.goalMet)
            pip?.finish(game.finishing)
            if game.came { gift?.arrive(after: 0.35); game.came = false }
            // One soft knock as it touches down.
            app.sounds.play(.land, after: 0.1)
        }
    }

    /// After going back to a backup: nothing said, offered or half done on the page belongs to what is there now.
    func startOver() { card = nil; later = nil; undo = nil; note = nil; weekBack = 0; game.got = []; game.came = false; unwrapping = false; reading = .no; tab = .today }

    /// A day begins with the window open. The first one of a month brings the card, like the first open does.
    func newDay() {
        weekBack = 0
        if let window, window.isVisible, state == "none", !asking, !special, typed.isEmpty, let c = game.newPostcard() { card = c; build() } else { refresh() }
    }
    /// It got dark or light since the town on the page was drawn.
    func look() { if let town, town.weather.light != game.weather.light { refresh() } }

    func refresh() { if let window, window.isVisible, !asking, !unwrapping, card == nil { build() } }

    /// Something is finished that was built before.
    func proud() { if window?.isVisible == true, tab == .today { pip?.lap() } }

    /// Keeps the time left right without rebuilding the window every second.
    func timeChanged() {
        if shown != shownState { refresh() } else { timeLine?.stringValue = left; moveOn() }
    }
    /// What this timer is to finish, if anything.
    private var aim: String? { state == "none" ? nil : app.aims.now?.text }
    private var left: String { app.model.displayText + (app.model.over ? " extra" : app.model.open ? " so far" : " left") + (app.model.running ? "" : app.model.held ? ", waiting for you" : ", paused") }

    /// Ready to type a time as soon as the window opens.
    private func focusEntry() {
        guard !asking, let field = entry?.field, let window, window.isKeyWindow else { return }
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
        guard t != tab || special else { return }
        let all = Tab.allCases, side: CGFloat = special || all.firstIndex(of: t)! > all.firstIndex(of: tab)! ? 1 : -1
        tab = t
        game.got = []; unwrapping = false; reading = .no
        card = nil; naming = false; renaming = nil; adding = false
        app.sounds.play(.tap)
        build(from: side)
    }

    /// A present is being opened, on a page of its own.
    private(set) var unwrapping = false
    /// The box waiting beside Pip, when there is one.
    private weak var gift: PresentBox?
    /// Something to show before the usual pages: what Pip just got, a present, a postcard or the paper.
    private var special: Bool { !game.got.isEmpty || unwrapping || card != nil || reading != .no }
    func unwrap() {
        guard game.waiting > 0 else { return }
        game.got = []; unwrapping = true
        build(from: 1)
    }

    private var mood: Mood {
        if game.onBreak { return .rest }
        switch state { case "running": return .work; case "held": return .wait; case "paused": return .rest; default: return game.goalMet ? .cheer : .happy }
    }

    /// The tabs and the gear stay put; only what is under them changes.
    private(set) var stage: Stage?
    private func makeStage(_ width: CGFloat) -> Stage {
        let gear = PressButton(image: symbol("gearshape.fill", 13, .medium, .secondaryLabelColor)!, says: "Settings", near: 26) { [weak self] in self?.settings() }
        let s = Stage(tabs: [Tab.today, .town].map { t in TextTab(t.rawValue) { [weak self] in self?.open(t) } }, gear: gear, width: width)
        stage = s
        return s
    }

    private var high: CGFloat = 0
    /// `side` is where a new page comes in from.
    private func build(from side: CGFloat = 0) {
        guard let window else { return }
        entry = nil; timeLine = nil; street = nil; town = nil; pip = nil
        shownState = shown
        if working { reading = .no } // the paper is for breaks
        game.pose()
        let stack = NSStackView(views: !game.got.isEmpty ? giftPage(game.got) : unwrapping ? presentPage() : card.map(cardPage) ?? (reading == .paper ? paperPage() : reading == .topics ? topicsPage() : tab == .today ? todayPage() : tab == .town ? townPage() : pipPage()))
        stack.orientation = .vertical
        stack.spacing = 20
        for v in stack.views { // small words belong to what is above them
            if v.identifier?.rawValue == "title", tab != .today || special || said { stack.setCustomSpacing(2, after: v) }
            if v is TimeEntry { stack.setCustomSpacing(6, after: v) }
            if v === pip || v.identifier?.rawValue == "pip" { stack.setCustomSpacing(special ? 20 : 12, after: v) }
        }
        stack.edgeInsets = NSEdgeInsets(top: 52, left: 30, bottom: 26, right: 30)
        if tab == .town, !special { stack.edgeInsets = NSEdgeInsets(top: 48, left: 12, bottom: 24, right: 12) }
        stack.widthAnchor.constraint(equalToConstant: Self.width + 60).isActive = true
        var size = stack.fittingSize
        // The three pages share one height. Resizing a window is the one thing that cannot be made smooth, so only the page moves.
        if tab == .today, !special { high = size.height } else if size.height < high {
            let spare = high - size.height, v = stack.views
            if tab != .town || special {
                stack.edgeInsets.top += spare / 2
                stack.edgeInsets.bottom += spare / 2
            } else { stack.setCustomSpacing(20 + spare, after: v[0]) }
            size.height = high
        }
        let stage = self.stage ?? makeStage(size.width)
        window.makeFirstResponder(nil)
        if window.contentView !== stage { window.contentView = stage; window.setContentSize(size) }
        stage.show(stack, size: size, tab: special ? nil : tab == .town ? 1 : 0, from: side)
        focusEntry()
    }

    private func friend(_ mood: Mood, _ side: CGFloat, onTap: (() -> Void)? = nil) -> PipView {
        let p = PipView(mood, game.wearing, side: side, onTap: onTap ?? { [app] in app.sounds.play(.pip) })
        pip = p
        return p
    }
    private func title(_ s: String) -> NSTextField { let t = text(s, 26, .bold); t.identifier = .init("title"); return t }
    /// The same with your name after it, if there is room for both.
    private func title(_ s: String, for you: String?) -> NSTextField {
        guard let you, !you.isEmpty else { return title(s) }
        let t = title(s + ", " + you)
        for size in stride(from: CGFloat(26), through: 21, by: -1) {
            t.font = roundedFont(size, .bold)
            if t.intrinsicContentSize.width <= Self.width { return t }
        }
        return title(s)
    }

    // MARK: The day

    /// Pip with a small hanger at the side: a click on either opens the outfits.
    private func wardrobe(_ p: PipView, beside paper: NSView? = nil) -> NSView {
        p.toolTip = "Dress Pip"
        p.setAccessibilityRole(.button)
        p.setAccessibilityLabel("Pip, opens the outfits")
        let b = PressButton(image: symbol("hanger", 12, .semibold, .secondaryLabelColor)!, says: "Dress Pip", round: 28) { [weak self] in self?.open(.pip) }
        let v = Wardrobe(b)
        v.addSubview(p); v.addSubview(b)
        p.translatesAutoresizingMaskIntoConstraints = false
        b.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([v.heightAnchor.constraint(equalTo: p.heightAnchor), v.widthAnchor.constraint(equalTo: p.widthAnchor, constant: paper == nil ? (game.waiting > 0 ? 144 : 72) : game.waiting > 0 ? 224 : 180),
                                     p.centerXAnchor.constraint(equalTo: v.centerXAnchor), p.topAnchor.constraint(equalTo: v.topAnchor),
                                     b.trailingAnchor.constraint(equalTo: p.trailingAnchor, constant: 36), b.bottomAnchor.constraint(equalTo: v.bottomAnchor, constant: -4)])
        if let paper {
            v.addSubview(paper)
            paper.translatesAutoresizingMaskIntoConstraints = false
            // A present stands on the left, and then the paper lies past the hanger.
            NSLayoutConstraint.activate([game.waiting > 0 ? paper.leadingAnchor.constraint(equalTo: b.trailingAnchor, constant: 8) : paper.trailingAnchor.constraint(equalTo: p.leadingAnchor, constant: -14), paper.bottomAnchor.constraint(equalTo: v.bottomAnchor, constant: -2)])
        }
        v.identifier = .init("pip")
        if game.waiting > 0 { // it stands there until you feel like it
            let box = PresentBox(side: 82) { [weak self] in self?.app.sounds.play(.tap); self?.unwrap() }
            box.translatesAutoresizingMaskIntoConstraints = false
            v.addSubview(box)
            NSLayoutConstraint.activate([box.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: 1), box.bottomAnchor.constraint(equalTo: p.bottomAnchor, constant: 8)])
            p.interest = box
            gift = box
        }
        return v
    }

    // Pip has the quiet space under the greeting only when nothing else needs it.
    private func deskNote(left: Int, done: Int) -> NSTextField? {
        guard state == "none", typed.isEmpty else { return nil }
        let town = game.townNamed.flatMap { $0.count <= 16 ? $0 : nil }
        // Same greeting all day, with a fresh one when Pip's day rolls over.
        let day = Calendar.current.ordinality(of: .day, in: .era, for: Daily.day(game.now(), .current)) ?? 0
        func pick(_ lines: [String]) -> String { lines[day % lines.count] }
        let words: String
        if game.onBreak {
            words = pick(["I'm off to wiggle my toes. Where are my toes?", "Take your time. I'll be here.", "Snack break! I packed us a watermelon.", "I'll keep your chair warm."])
        } else if left <= 0 {
            if let town { words = pick(["I'll turn out the lights in \(town).", "Parade in \(town)! You lead.", "All of \(town) is waving!"]) }
            else { words = ["I did a victory lap. Then I did twelve more.", "I'll tuck the town in.", "I booked a marching band. It's all ducks."][game.sessions.count % 3] }
        } else if done > 0, let last = game.today.last {
            if last.flag { words = pick(["See that little flag? That's yours.", "Your flag! I'm waving back!", "You did it! Can I do a lap?"]) }
            else if left == 1 { words = "One more building and our street is full." }
            else { words = ["I can see our house from here!", "A roof! I'm going up there to wave.", "The neighbors waved! I waved my whole body."][done % 3] }
        } else if game.sessions.isEmpty {
            words = "You pick the first thing. I'll find my hard hat."
        } else if let town {
            words = pick(["It's good to be back in \(town).", "Wake up, \(town)! We're here!", "First stop, \(town)!"])
        } else {
            let hour = Calendar.current.component(.hour, from: game.now())
            switch hour {
            case 0..<4: words = "Still up? I'll keep you company."
            case 4..<12: words = pick(["I beat the sun to work! It was very close.", "I saved you the sunny chair.", "I'm up! I'm round! I'm ready!", "Guess who missed you. ME."])
            case 12..<17: words = pick(["I saved you a seat by the window.", "You're here! I'm doing my little wiggle.", "I had a nap and dreamed we owned a bakery."])
            default: words = pick(["I left the desk lamp on for you.", "I brought a blanket big enough for both of us.", "I asked the moon to stay up with us."])
            }
        }
        let line = text(words, 13, .medium, .secondaryLabelColor)
        return line.intrinsicContentSize.width <= Self.width ? line : nil
    }

    /// There is a small line under the headline.
    private var said = false
    private func todayPage() -> [NSView] {
        let done = game.today.count, left = game.size.rawValue - done
        // Your name is only for the first hello of a day and the moment it is done.
        let head = left <= 0 ? title("Done for today", for: justDone ? game.you : nil) : done == 0 ? title(game.greeting, for: game.hello == game.greeting ? nil : game.you) : title(left == 1 ? "One to go" : "\(left) to go")
        let street = StreetView(game.today, plots: max(0, left), prize: left <= 0 ? game.prize : nil, width: Self.width, snowy: game.world?.white ?? (game.holiday == .christmas),
                                present: game.presentIn.map { done + $0 - 1 })
        street.onRemove = { [weak self] s in
            guard let self else { return }
            app.sounds.play(.tap)
            let i = game.remove(s)
            undo = { [weak self] in self?.game.putBack(s, at: i) }
            changed()
        }
        self.street = street

        let sizes = BubbleButton("\(game.size.title) day ▾", filled: false) { [weak self] in self?.pickSize() }
        sizes.setAccessibilityLabel("Size of the day: \(game.size.title), \(game.size.rawValue) sessions")
        self.sizes = sizes

        let minutes = game.onBreak ? Game.rest : app.model.lastDuration >= Game.shortest ? app.model.lastDuration : 1500
        let line = note.map { noteSeen = true; return text($0, 13, .medium, .secondaryLabelColor) } ?? deadlineLine() ?? deskNote(left: left, done: done)
        said = line != nil
        var parts: [NSView] = [wardrobe(friend(mood, 104) { [weak self] in self?.open(.pip) }, beside: paperLies ? FoldedPaper { [weak self] in self?.read() } : nil), head] + (line.map { [$0] } ?? [])
        if state != "none", !app.planning {
            let line = text(self.left, 20, .semibold)
            timeLine = line
            let go = BubbleButton(app.model.running ? "Pause" : "Resume") { [weak self] in self?.app.togglePause() }
            let new = BubbleButton("New time", filled: false) { [weak self] in
                self?.app.sounds.play(.tap); self?.app.planNext(); self?.build()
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
            let e = TimeEntry(app: app, typed: typed, usual: minutes)
            e.onCancel = { [weak self] in self?.window?.close() }
            e.onStart = { [weak self] in self?.starting = true; self?.window?.close(); self?.starting = false }
            e.onType = { [weak self] in self?.typed = $0 }
            entry = e
            parts.append(e)
        }
        var low: [NSView] = [sizes]
        if undo != nil { low = [text("Removed", 13, .medium, .secondaryLabelColor), BubbleButton("Undo", filled: false) { [weak self] in self?.putBack() }] }
        else if offersFocus {
            low = [text("Should Pip bring you back when you drift?", 13, .medium, .secondaryLabelColor), BubbleButton("Yes", filled: false) { [weak self] in self?.keep(true) },
                   BubbleButton("No", filled: false) { [weak self] in self?.keep(false) }]
        } else if resting, app.paper.offers, mayAsk, game.sessions.count > game.today.count {
            app.paper.offerSeen()
            low = [text("Want the paper on your break?", 13, .medium, .secondaryLabelColor), BubbleButton("Pick topics", filled: false) { [weak self] in self?.turnTo(.topics) },
                   BubbleButton("No thanks", filled: false) { [weak self] in self?.app.paper.answer(); self?.app.sounds.play(.tap); self?.build() }]
        }
        // One quiet word on what is near. A day that is done asks for nothing more.
        else if left > 0, !game.onBreak, let soon = game.soon(now: state != "none" && !app.planning && !app.resting) { low.append(text(soon, 12, .medium, .secondaryLabelColor)) }
        let bottom = NSStackView(views: low)
        bottom.spacing = 10
        return parts + [labels(), street, bottom]
    }

    // MARK: The paper

    private enum Reading { case no, paper, topics }
    private var reading = Reading.no
    /// A session is on, running or not. No paper then, whatever is picked.
    private var working: Bool { state != "none" && !app.resting }
    private var resting: Bool { state != "none" && app.resting }
    /// It lies next to Pip on a break, and once a session is done.
    var paperLies: Bool { !app.paper.topics.isEmpty && (resting || state == "none" && !game.today.isEmpty) }
    func read() { app.paper.fetch(); turnTo(.paper) }
    private func turnTo(_ r: Reading) {
        let back = r == .no
        reading = r
        app.sounds.play(.tap)
        build(from: back ? -1 : 1)
    }
    /// The headlines are in.
    func paperCame() { if reading == .paper { refresh() } }

    private func paperPage() -> [NSView] {
        let p = app.paper, now = p.now(), none = p.page.isEmpty
        let head = title(p.loading ? "On its way" : none ? "No paper today" : "The paper")
        if p.loading || none { head.identifier = nil } // nothing right under it
        var parts: [NSView] = [head]
        if !p.loading, !none {
            let rows = NSStackView(views: p.page.map { h in HeadlineRow(h, now: now) { [app] in app.sounds.play(.tap); app.openPage(h.link) } })
            rows.orientation = .vertical
            rows.spacing = 2
            parts += [text(now.formatted(.dateTime.weekday(.wide).month(.wide).day()), 13, .medium, .secondaryLabelColor), rows, text("Enjoy the rest of your break.", 13, .medium, .secondaryLabelColor)]
        }
        let done = NSStackView(views: [BubbleButton("Done") { [weak self] in self?.turnTo(.no) }, BubbleButton("Topics", filled: false) { [weak self] in self?.turnTo(.topics) }])
        done.orientation = .vertical
        done.spacing = 8
        return parts + [done]
    }

    private func topicsPage() -> [NSView] {
        let tiles = Topic.allCases.map { t in TopicTile(t, on: app.paper.topics.contains(t)) { [weak self] in self?.app.paper.toggle(t); self?.app.sounds.play(.tap); self?.build() } }
        let grid = NSStackView(views: [tiles[0..<3], tiles[3..<6]].map { let row = NSStackView(views: Array($0)); row.spacing = 12; return row })
        grid.orientation = .vertical; grid.spacing = 12
        let honest = NSTextField(wrappingLabelWithString: "Headlines are the only thing Pip goes online for. The news sites see a visit from your Mac, like any other, and nothing else about you.")
        honest.font = .systemFont(ofSize: 12); honest.textColor = .secondaryLabelColor; honest.isSelectable = false; honest.alignment = .center
        honest.preferredMaxLayoutWidth = 320
        return [title("Headlines on breaks"), text("Up to five stories, with time left for you.", 13, .medium, .secondaryLabelColor), grid, honest, BubbleButton("Done") { [weak self] in self?.turnTo(.no) }]
    }

    // MARK: What it is all for

    private var dating = false { didSet { if dating != oldValue { dateless = "" } } }
    /// What was typed without a date in it, while Pip asks when it is.
    private var dateless = ""
    private var dateHint: String { dateless.isEmpty ? "Essay Jan 14, exam in 3 days" : "When is \(dateless.count > 18 ? dateless.prefix(17) + "…" : dateless[...])?" }
    /// The next big thing, if there is one. Click it for the others.
    private func deadlineLine() -> NSView? {
        if dating {
            let well = WellField(250, high: 28, font: .systemFont(ofSize: 13)), f = well.field
            f.alignment = .center
            f.placeholderString = dateHint
            f.delegate = self
            f.identifier = .init("deadline")
            f.setAccessibilityLabel("Deadline")
            type(in: f)
            return well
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
            let none = NSMenuItem(title: "No deadlines found", action: nil, keyEquivalent: ""); none.isEnabled = false
            m.addItem(none)
            m.addItem(ActionItem("Add a Google account to this Mac…") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Internet-Accounts-Settings.extension")!) })
        }
        for d in found { m.addItem(ActionItem("\(d.title), \(app.deadlines.when(d))") { [weak self] in self?.app.deadlines.add(d); self?.app.sounds.play(.tap); self?.changed() }) }
        m.popUp(positioning: nil, at: NSPoint(x: 0, y: view.bounds.height), in: view)
    }

    // MARK: The town

    private func townPage() -> [NSView] {
        // Under the island, only what the week was like.
        let low = NSStackView(views: [week()])
        low.orientation = .vertical
        low.spacing = 14
        let things = game.town, size = NSSize(width: Self.width + 60 - 24, height: max(330, high - 48 - 20 - low.fittingSize.height - 24))
        var next: (String, Double)?
        if state != "none", !app.resting, !app.model.over { next = (game.label.icon, app.model.total) }
        let new = max(0, things.count - app.defaults.integer(forKey: "town.seen"))
        app.defaults.set(things.count, forKey: "town.seen")
        let v = TownScene(things, best: game.best, size: size, weather: game.weather, sign: 58, pip: Icon.fit(150, "pip " + mood.rawValue + game.wearing.joined(separator: "+")) { [game, mood] in Pip.picture(mood, game.wearing) },
                          rising: next.map { (icon: $0.0, seconds: $0.1) }, fresh: new, glad: game.goalMet, visitors: game.visitors)
        v.words = { [weak self] s in
            let goal = self?.app.aims.records.last { abs($0.at.timeIntervalSince(s.at)) < 5 }?.text
            return (goal ?? s.label, (goal == nil ? "" : s.label + ", ") + "\(max(1, Int((s.seconds / 60).rounded()))) min, " + s.at.formatted(.dateTime.month().day()))
        }
        v.onTap = { [weak self] in self?.app.sounds.play($0) }
        if new > 0, TownScene.moves { app.sounds.play(.land, after: 0.62) }
        town = v
        moveOn()
        let n = game.sessions.count
        let words = n == 0 ? things.isEmpty ? "Your first session builds the first home" : "Your first session builds the next one" : "\(n) built in " + Postcard.hours(game.sessions.reduce(0) { $0 + $1.seconds })
        // With a name of its own, how big it is becomes a small word.
        let ink = v.ink, big = game.townSize, line = text(game.townNamed == nil || n == 0 ? words : "\(big.prefix(1).uppercased() + big.dropFirst()), " + words, 12, .semibold, ink.withAlphaComponent(0.8))
        let name = naming ? townField(ink) : SignButton(game.townName, ink: ink, width: 324) { [weak self] in self?.openTownMenu() }
        townSign = name
        let lines = [name, inset(line)]
        let sign = NSStackView(views: lines)
        sign.orientation = .vertical
        sign.alignment = .leading
        sign.spacing = naming ? 3 : 0
        sign.translatesAutoresizingMaskIntoConstraints = false
        v.addSubview(sign)
        NSLayoutConstraint.activate([sign.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: 12), sign.topAnchor.constraint(equalTo: v.topAnchor, constant: 11)])
        return [v, low]
    }
    /// Lines up with the words on the sign, which has room around it.
    private func inset(_ t: NSView) -> NSView {
        let v = NSStackView(views: [t])
        v.edgeInsets = NSEdgeInsets(top: 0, left: 8, bottom: 0, right: 0)
        return v
    }
    private weak var townSign: NSView?
    private func openTownMenu() {
        guard let v = townSign else { return }
        townMenu.popUp(positioning: nil, at: NSPoint(x: 0, y: v.isFlipped ? v.bounds.height + 4 : -4), in: v)
    }
    /// What there is to do with the town.
    var townMenu: NSMenu {
        let m = NSMenu()
        m.autoenablesItems = false
        m.addItem(ActionItem(game.townNamed == nil ? "Name Your Town…" : "Rename Town…") { [weak self] in self?.app.sounds.play(.tap); self?.edit(.naming) })
        m.addItem(TownMenu.world(app))
        if let book = TownMenu.guestBook(app) { m.addItem(book) } // nil until a guest was met
        m.addItem(.separator())
        let card = game.postcardNow, send = ActionItem("Save a Postcard…") { [weak self] in self?.app.sounds.play(.tap); self?.card = card; self?.build(from: 1) }
        send.isEnabled = card != nil
        if card == nil { send.toolTip = "After the first session this month" }
        m.addItem(send)
        return m
    }
    /// The sign turns into a field. Return keeps the name, Esc leaves it, and an empty one takes it away.
    private func townField(_ ink: NSColor) -> NSView {
        // As high as the sign, with the words in the same place, so nothing moves.
        let well = WellField(250, high: 34, font: roundedFont(20, .bold)), f = well.field
        well.fill = (ink.usingColorSpace(.sRGB)?.redComponent ?? 0) > 0.5 ? NSColor.black.withAlphaComponent(0.26) : NSColor.white.withAlphaComponent(0.5)
        f.textColor = ink
        f.stringValue = game.townNamed ?? ""
        f.placeholderAttributedString = NSAttributedString(string: game.townName, attributes: [.font: roundedFont(20, .bold), .foregroundColor: ink.withAlphaComponent(0.5)])
        f.delegate = self
        f.identifier = .init("town")
        f.setAccessibilityLabel("Name of the town")
        type(in: f)
        return well
    }
    /// The keyboard goes to a field that has just come up. Not in the picture tests, where someone may be typing elsewhere.
    static var types = true
    private func type(in f: NSTextField) {
        guard let window, Self.types else { return }
        DispatchQueue.main.async { if f.window != nil { window.invited = true; window.makeKey(); window.makeFirstResponder(f) } }
    }

    // MARK: The postcard

    /// Last month, once, or this one so far from the town's menu.
    private func cardPage(_ c: Postcard) -> [NSView] {
        // Asked for, it is there to be saved. Come by itself, Return puts it away and the day can start.
        let save = BubbleButton("Save Picture…", filled: tab == .town) { [weak self] in c.save(over: self?.window) { ok in self?.app.sounds.play(ok ? .land : .reject) } }
        let done = BubbleButton("Done", filled: tab != .town) { [weak self] in self?.putCardAway() }
        let buttons = NSStackView(views: tab == .town ? [save, done] : [done, save])
        buttons.orientation = .vertical
        buttons.spacing = 10
        return [PostcardView(c, width: 344), buttons]
    }
    private func putCardAway() {
        app.sounds.play(.tap)
        card = nil
        build(from: tab == .town ? -1 : 1)
    }
    /// What is going up while you work rises with the time.
    private func moveOn() { if app.model.total > 0 { town?.progress(app.model.risen) } }

    // MARK: Pip

    private func pipPage() -> [NSView] {
        let page = WardrobePage(app) { [weak self] in self?.app.sounds.play(.tap); self?.unwrap() }
        pip = page.pip
        return [page, BubbleButton("Done") { [weak self] in self?.open(.today) }]
    }
    private func presentPage() -> [NSView] {
        [Unwrapping(app) { [weak self] in self?.unwrapping = false; self?.tab = .today; self?.build(from: 1) }]
    }

    /// Shown once, right after the session that brought it.
    private func giftPage(_ new: [Gift]) -> [NSView] {
        // Something from the season may be under what he chose himself, and here it is seen.
        let on = game.wearing, hidden = new.first { !on.contains($0.id) }
        let p = PipView(.cheer, hidden.map(game.trying) ?? on, side: 238, tall: true) { [app] in app.sounds.play(.pip) }
        pip = p
        gotSeen = new
        let words = Self.arrival(new), size = [26, 24, 22, 20, 18].first { NSAttributedString(string: words, attributes: [.font: roundedFont($0, .bold)]).size().width <= Self.width } ?? 17
        let t = text(words, size, .bold); t.identifier = .init("title")
        return [p, t, text(game.why(new), 13, .medium, .secondaryLabelColor),
                BubbleButton("Love it") { [weak self] in self?.game.got = []; self?.app.sounds.play(.day); self?.tab = .today; self?.build(from: 1) }]
    }

    /// A row of icons with names underneath. The one in use is underlined.
    private func labels() -> NSView {
        var tabs: [NSView] = game.labels.map { l in
            if l == renaming { return nameField(l.name, "Name it", "rename") }
            let t = LabelTab(l.name, icon: l.icon, on: !game.onBreak && l == game.label) { [weak self] in self?.choose(l) }
            t.menu = NSMenu()
            t.menu!.addItem(ActionItem("Rename…") { [weak self] in self?.app.sounds.play(.tap); self?.edit(.renaming(l)) })
            t.menu!.addItem(ActionItem("Building…") { [weak self, weak t] in
                guard let t else { return }
                self?.app.sounds.play(.tap)
                BuildingGrid.show(from: t, l.icon) { i in self?.game.setIcon(l, i); self?.app.sounds.play(.tap); self?.changed() }
            })
            if game.labels.count > 1 {
                t.menu!.addItem(.separator())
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
            if app.planning { app.planBreak(!game.onBreak) } else { game.onBreak.toggle() }
            app.sounds.play(.tap); changed()
        })
        if adding {
            let pick = BuildingPicker(newIcon ?? game.building(for: ""), side: 20) { [weak self] i in self?.newIcon = i; self?.app.sounds.play(.tap) }
            newPick = pick
            // The two belong together, also when the row is full.
            let f = nameField("", "Name it", "label"), both = NSView(frame: NSRect(x: 0, y: 0, width: pick.frame.width + 6 + f.frame.width, height: 30))
            pick.setFrameOrigin(NSPoint(x: 0, y: 1)); f.setFrameOrigin(NSPoint(x: pick.frame.width + 6, y: 3))
            both.addSubview(pick); both.addSubview(f)
            tabs.append(both)
        } else if game.labels.count < 8 {
            tabs.append(LabelTab("Add", icon: nil, on: false) { [weak self] in self?.app.sounds.play(.tap); self?.edit(.adding) })
        }
        return FlowView(tabs, width: Self.width, line: LabelTab.height, gap: 3)
    }

    /// One small field at a time. The menus open them, and the tests.
    enum Edit { case adding, renaming(Label), naming }
    func edit(_ e: Edit) {
        adding = false; renaming = nil; naming = false; dating = false
        switch e { case .adding: adding = true; case .renaming(let l): renaming = l; case .naming: naming = true }
        build()
    }
    private func nameField(_ s: String, _ hint: String, _ id: String) -> WellField {
        let well = WellField(96, font: .systemFont(ofSize: 12)), f = well.field
        f.stringValue = s
        f.placeholderString = hint
        f.delegate = self
        f.identifier = .init(id)
        f.setAccessibilityLabel(id == "rename" ? "New name for \(s)" : "New label")
        type(in: f)
        return well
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
        PressButton(image: symbol(name, 10, .semibold, .tertiaryLabelColor)!, says: what, press: run)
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
    var note: String? { didSet { noteSeen = false; recordDay = nil } }
    private var noteSeen = false
    /// The day a record was made, while it is the note. The next day it is old news.
    private var recordDay: String?
    func say(record: String?) { note = record; recordDay = record == nil ? nil : game.day(game.now()) }
    /// What Pip got that was on the page already. The rest waits until you open it.
    private var gotSeen: [Gift] = []
    private var undo: (() -> Void)?
    /// Brings back what was removed last.
    func putBack() {
        guard let undo else { return }
        self.undo = nil
        undo()
        app.sounds.play(.land)
        changed()
    }

    /// Pip asks one thing at a time, on a day with something done. A new present goes first, but one you leave for later doesn't hold him back.
    private var mayAsk: Bool { !game.today.isEmpty && (game.waiting == 0 || !game.presentToday) }
    /// Asked once, when there is something to protect: after the second session.
    private var offersFocus: Bool { state == "none" && mayAsk && game.sessions.count > 1 && !app.focus.on && !app.defaults.bool(forKey: "askedFocus") && !dating }
    private func keep(_ yes: Bool) {
        app.sounds.play(.tap)
        app.defaults.set(true, forKey: "askedFocus")
        if yes { note = "Your Mac may ask to let Pip see which site is open."; app.setFocus(true) }
        build()
    }
    private var weekBack = 0
    private func turn(_ n: Int) { weekBack = max(0, weekBack + n); app.sounds.play(.tap); build() }

    /// Everything that happened on a day: what was built, then what was set out to do.
    func story(of date: Date) -> [(icon: String, what: String, more: String)] {
        let d = game.day(date), time = Date.FormatStyle(date: .omitted, time: .shortened)
        let built = game.sessions.filter { game.day(of: $0) == d }.map { ($0.icon, $0.label, "\(max(1, Int(($0.seconds / 60).rounded()))) min, \($0.at.formatted(time))") }
        let goals = app.aims.records.filter { game.day($0.at) == d }.map { r in
            (r.done ? "flag" : "", r.text, "\(max(1, Int((r.spent / 60).rounded()))) min, " + (!r.done ? "not finished" : r.guess > 0 ? "guessed \(max(1, Int((r.guess / 60).rounded())))" : "no guess"))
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
    /// Not a break.
    private func work() { if app.planning { app.planBreak(false) } else { game.onBreak = false } }

    func choose(_ l: Label) {
        work()
        game.label = l
        app.sounds.play(.tap)
        app.view.refresh()
        refresh()
    }
    private func settings() {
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
    /// Esc leaves the small field, not the window.
    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        guard command == #selector(NSResponder.cancelOperation(_:)) else { return false }
        dating = false; adding = false; naming = false; renaming = nil; newIcon = nil
        app.sounds.play(.tap)
        changed()
        return true
    }
    /// The building goes along with the name, until one is picked.
    func controlTextDidChange(_ note: Notification) {
        guard let f = note.object as? NSTextField, f.identifier?.rawValue == "label", newIcon == nil else { return }
        newPick?.show(game.building(for: f.stringValue))
    }
    func controlTextDidEndEditing(_ note: Notification) {
        guard let f = note.object as? NSTextField else { return }
        if f.identifier?.rawValue == "deadline" {
            guard dating else { return }
            let typed = f.stringValue.trimmingCharacters(in: .whitespaces), all = app.deadlines
            // The date alone is enough once the name is known.
            if let d = (dateless.isEmpty ? nil : all.read(dateless + " " + typed, label: game.label.name)) ?? all.read(typed, label: game.label.name) { all.add(d); app.sounds.play(.land) }
            else if !typed.isEmpty {
                app.sounds.play(.reject)
                if dateless.isEmpty { dateless = typed }
                f.placeholderString = dateHint
                f.stringValue = ""
                return
            }
            dating = false
            DispatchQueue.main.async { [weak self] in self?.changed() }
            return
        }
        if f.identifier?.rawValue == "town" {
            guard naming else { return }
            naming = false
            game.townNamed = f.stringValue
            app.sounds.play(game.townNamed == nil ? .tap : .land)
            DispatchQueue.main.async { [weak self] in self?.changed() }
            return
        }
        if let l = renaming, f.identifier?.rawValue == "rename" {
            renaming = nil
            if let new = game.rename(l, f.stringValue) {
                for d in app.deadlines.coming where d.label == l.name { app.deadlines.remove(d); app.deadlines.add(.init(title: d.title, day: d.day, label: new.name)) }
                app.sounds.play(.land)
            } else if Game.tidy(f.stringValue, 18) != l.name { app.sounds.play(.reject) }
            DispatchQueue.main.async { [weak self] in self?.changed() }
            return
        }
        guard adding else { return }
        adding = false
        let name = f.stringValue
        if !name.isEmpty { work(); game.addLabel(name, icon: newIcon); app.sounds.play(.tap) }
        newIcon = nil
        DispatchQueue.main.async { [weak self] in self?.changed() }
    }
}

/// Pip's corner of the page. The hanger shows when you come near.
private final class Wardrobe: NSView, Drifts {
    func drift(_ p: CGPoint) { layer?.shift(p.x * 5, p.y * 3) }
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

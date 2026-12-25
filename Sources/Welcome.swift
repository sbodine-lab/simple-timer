import AppKit

/// The first thing you see. Five short pages, and something to do on each: by the end Pip is yours and your town has a home.
/// Return or the right arrow moves on, and closing it early just means it is there next time.
final class Welcome: NSObject, NSTextFieldDelegate {
    enum Page: CaseIterable { case hello, pip, build, work, day }
    /// Someone who has a town keeps the kinds of work they already made.
    private var pages: [Page] { app.welcomed ? [.hello, .pip, .build, .day] : Page.allCases }
    var chosen: [Label] = []
    /// The practice timer has run, and the first home is up.
    private(set) var built = false

    private unowned let app: AppDelegate
    private(set) var window: QuietWindow?
    private(set) var page = Page.hello
    private(set) var demo: Demo?
    private let stage = NSView()
    private var bar: NSView?

    static let size = NSSize(width: 600, height: 580)
    /// Everything on the page, from the top down.
    private var shown: [NSView] = []

    init(app: AppDelegate) { self.app = app }

    func show(takeFocus: Bool, again: Bool = false) {
        let fresh = window == nil || again
        let w = window ?? build()
        let opens = !w.isVisible
        // What you had before is picked already.
        if fresh, !app.welcomed, app.defaults.object(forKey: "game.labels") != nil { chosen = app.game.labels }
        if fresh { demo?.stop(); demo = nil; built = false; asks = !app.welcomed || again; all = false; go(to: .hello) } else if opens, page == .build, !built { go(to: .build) }
        w.present(takeFocus: takeFocus)
        if opens { enter() }
        if takeFocus { focus() }
    }

    /// The first moment: Pip drops in, and everything else comes up to meet it.
    private func enter() {
        guard Feel.on else { return }
        let views = shown
        guard page == .hello, let pip = views.first as? PipView else { return Feel.enter(views + [bar].compactMap { $0 }) }
        pip.fall(from: 330)
        pip.rock(0.22, after: 0.9)
        app.sounds.play(.land, after: PipView.landing)
        Feel.enter(Array(views.dropFirst()) + [bar].compactMap { $0 }, after: PipView.landing + 0.12, step: 0.09, rise: 22)
    }

    private func build() -> QuietWindow {
        let w = QuietWindow()
        window = w
        let root = NSView(frame: NSRect(origin: .zero, size: Self.size))
        stage.frame = NSRect(x: 0, y: 56, width: Self.size.width, height: Self.size.height - 56)
        stage.wantsLayer = true
        root.addSubview(stage)
        w.contentView = root
        w.setContentSize(Self.size)
        w.onArrow = { [weak self] step in
            guard let self else { return }
            if step == 1 { next() } else if step == -1 { back() }
        }
        return w
    }

    // MARK: Moving around

    func next() {
        guard let i = pages.firstIndex(of: page), i + 1 < pages.count else { return }
        let p = pages[i + 1]
        app.sounds.play(.tap)
        go(to: p, from: .fromRight)
    }
    func back() {
        guard let i = pages.firstIndex(of: page), i > 0 else { return }
        let p = pages[i - 1]
        app.sounds.play(.tap)
        go(to: p, from: .fromLeft)
    }

    /// What a page is made of. The words stand at the same height on every page like it, and so does the button that moves on, so only what is between them changes.
    private struct Sheet { var top: CGFloat = 40, head: [NSView], body: [NSView] = [], gap: CGFloat = 16, action: NSView? = nil }

    func go(to page: Page, from side: CATransitionSubtype? = nil) {
        guard let window else { return }
        // Whatever is half typed belongs to the page it was typed on.
        window.makeFirstResponder(nil)
        keepName()
        self.page = page
        if page != .build { demo?.stop() }
        let sheet = content(page), room = NSLayoutGuide()
        stage.subviews.forEach { $0.removeFromSuperview() }
        stage.layoutGuides.forEach(stage.removeLayoutGuide)
        func column(_ views: [NSView], _ gap: CGFloat) -> NSStackView {
            let v = NSStackView(views: views)
            v.orientation = .vertical
            v.spacing = gap
            v.translatesAutoresizingMaskIntoConstraints = false
            stage.addSubview(v)
            v.centerXAnchor.constraint(equalTo: stage.centerXAnchor).isActive = true
            return v
        }
        let head = column(sheet.head, 4)
        for v in sheet.head where v is PipView { head.setCustomSpacing(14, after: v) }
        head.topAnchor.constraint(equalTo: stage.topAnchor, constant: sheet.top).isActive = true
        stage.addLayoutGuide(room)
        // A button is 44 high, with 22 under it. A page without one keeps that room as well.
        NSLayoutConstraint.activate([room.topAnchor.constraint(equalTo: head.bottomAnchor), room.bottomAnchor.constraint(equalTo: stage.bottomAnchor, constant: -66)])
        if !sheet.body.isEmpty { column(sheet.body, sheet.gap).centerYAnchor.constraint(equalTo: room.centerYAnchor).isActive = true }
        if let b = sheet.action { column([b], 0).centerYAnchor.constraint(equalTo: stage.bottomAnchor, constant: -44).isActive = true }
        shown = sheet.head + sheet.body + [sheet.action].compactMap { $0 }
        if let side, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            let t = CATransition()
            t.type = .push; t.subtype = side; t.duration = 0.34
            t.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.8, 0.2, 1)
            stage.layer?.add(t, forKey: "page")
        }
        bar?.removeFromSuperview()
        bar = bottomBar()
        window.contentView!.addSubview(bar!)
        window.makeFirstResponder(nil)
        focus()
    }

    // MARK: Your name

    /// Only someone new is asked, or whoever takes the tour on purpose.
    private var asks = false
    private weak var name: NSTextField?
    private func nameField() -> NSView {
        let well = WellField(200, high: 36, font: roundedFont(17, .semibold)), f = well.field
        f.stringValue = app.game.you ?? Game.firstName()
        f.alignment = .center
        f.placeholderString = "Your name (optional)"
        f.delegate = self
        f.setAccessibilityLabel("What Pip calls you")
        name = f
        return well
    }
    /// Whatever stands in the field when you go on.
    private func keepName() { if let name { app.game.you = name.stringValue; self.name = nil } }

    private func focus() {
        if page == .build, !built, demo?.model.phase == .input, let field = demo?.view.field { window?.makeFirstResponder(field) }
    }

    /// Back, where you are, and a way to skip ahead.
    private func bottomBar() -> NSView {
        let v = NSView(frame: NSRect(x: 0, y: 16, width: Self.size.width, height: 26))
        let dots = NSStackView(views: pages.map { p in
            let d = NSImageView(image: symbol("circle.fill", 6, .regular, p == page ? accent : .secondaryLabelColor)!)
            d.setAccessibilityElement(false)
            return d
        })
        dots.spacing = 7
        dots.setFrameSize(dots.fittingSize)
        dots.setFrameOrigin(NSPoint(x: (v.bounds.width - dots.frame.width) / 2, y: (26 - dots.frame.height) / 2))
        v.addSubview(dots)
        func link(_ title: String, _ right: Bool, _ press: @escaping () -> Void) {
            let b = BubbleButton(title, filled: false, press: press)
            b.setFrameSize(b.fittingSize)
            b.setFrameOrigin(NSPoint(x: right ? v.bounds.width - b.frame.width - 18 : 18, y: 1))
            b.translatesAutoresizingMaskIntoConstraints = true
            v.addSubview(b)
        }
        if page != .hello { link("Back", false) { [weak self] in self?.back() } }
        if page != .day { link("Skip", true) { [weak self] in self?.app.sounds.play(.tap); self?.go(to: .day, from: .fromRight) } }
        return v
    }

    // MARK: Pages

    private func content(_ page: Page) -> Sheet {
        func forward(_ title: String) -> BubbleButton { BubbleButton(title) { [weak self] in self?.next() } }
        switch page {
        case .hello:
            let pip = friend(.hello, 210)
            if window?.isVisible == true { DispatchQueue.main.async { pip.hop() } }
            return Sheet(top: 44, head: [pip, heading("Hi, I'm Pip!", 34), note("I'm your timer. I'm SO glad you're here!" + (asks ? " What should I call you?" : ""))], body: asks ? [nameField()] : [], action: forward("Hi, Pip"))

        case .pip:
            let dots = ToneDot.row(app, gap: 10) { [weak self] in
                guard let self else { return }
                go(to: .pip)
                pip?.hop()
            }
            return Sheet(top: 44, head: [friend(.happy, 210), heading("What color am I?", 34), note("Pick one. I want to see myself in blue!")], body: [dots], action: forward("That's you"))

        case .build:
            return built ? home(forward("Next")) : typing()

        case .work:
            let tiles = offer.map { l in
                let t = WorkTile(l, on: chosen.contains { $0.name == l.name }, size: all ? .tiny : .small) { [weak self] in self?.pick(l) }
                t.menu = NSMenu()
                t.menu!.addItem(ActionItem("Building…") { [weak self, weak t] in
                    guard let t else { return }
                    self?.app.sounds.play(.tap)
                    BuildingGrid.show(from: t, l.icon) { i in self?.change(l, to: i) }
                })
                return t
            }
            let columns = all ? 7 : 6
            let rows = stride(from: 0, to: tiles.count, by: columns).map { i -> NSView in
                let row = NSStackView(views: Array(tiles[i..<min(i + columns, tiles.count)]))
                row.spacing = all ? 0 : 4
                return row
            }
            let grid = NSStackView(views: rows)
            grid.orientation = .vertical
            grid.spacing = all ? 0 : 6
            let well = WellField(190, high: 28, font: .systemFont(ofSize: 14)), own = well.field
            own.placeholderString = "Something else"
            own.delegate = self
            own.setAccessibilityLabel("Something else you work on")
            let pick = BuildingPicker(fitting(""), side: 22) { [weak self] icon in self?.ownIcon = icon; self?.app.sounds.play(.tap) }
            ownIcon = nil; ownPick = pick
            let line = NSStackView(views: [pick, well]); line.spacing = 8
            if !all { line.insertView(Pill("More") { [weak self] in self?.app.sounds.play(.tap); self?.all = true; self?.go(to: .work) }, at: 0, in: .leading); line.setCustomSpacing(18, after: line.views[0]) }
            return Sheet(head: [heading("What do you work on?"), note("Pick a few. Each builds a different place in town.")], body: [grid, line], gap: all ? 12 : 20, action: forward("Next"))

        case .day:
            let days = NSStackView(views: DaySize.allCases.map { d in
                DayTile(d, on: d == app.game.size) { [weak self] in
                    self?.app.game.size = d
                    self?.app.sounds.play(.tap)
                    self?.go(to: .day)
                }
            })
            days.spacing = 8
            let bubbles = NSStackView(views: presetMinutes.prefix(3).map { m in
                BubbleButton("\(m)", big: true) { [weak self] in self?.finish(Double(m) * 60) }
            })
            bubbles.spacing = 16
            return Sheet(head: [heading("How many sessions today?")], body: [days, note("Pick a time to start. I've got the clock."), bubbles], gap: 18,
                         action: BubbleButton("Maybe later", filled: false) { [weak self] in self?.app.sounds.play(.tap); self?.finish(nil) })
        }
    }

    // MARK: Kinds of work

    /// Every kind is on the page, and not only the usual ones.
    private var all = false
    /// What there is to pick from. The usual ones first, but whatever was chosen is always there to see.
    private var offer: [Label] {
        let known = Kind.offered(besides: chosen), made = chosen.filter { c in !known.contains { $0.name == c.name } }
        guard !all else { return known + made }
        var first = Array(known.prefix(Kind.common.count))
        let extra = known.dropFirst(first.count).filter { k in chosen.contains { $0.name == k.name } } + made
        for _ in extra { if let i = first.lastIndex(where: { f in !chosen.contains { $0.name == f.name } }) { first.remove(at: i) } }
        return first + extra
    }
    private func pick(_ l: Label) {
        if let i = chosen.firstIndex(where: { $0.name == l.name }) { chosen.remove(at: i) } else if chosen.count < 8 { chosen.append(l) } else { return app.sounds.play(.reject) }
        app.sounds.play(.tap)
        go(to: .work)
    }
    /// Another building for one of them, which picks it too.
    private func change(_ l: Label, to icon: String) {
        if let i = chosen.firstIndex(where: { $0.name == l.name }) { chosen[i].icon = icon } else if chosen.count < 8 { chosen.append(Label(name: l.name, icon: icon)) }
        app.sounds.play(.tap)
        go(to: .work)
    }
    /// The building for "Something else", if one was picked. Without that it goes by the name.
    private var ownIcon: String?
    private weak var ownPick: BuildingPicker?
    /// What the name stands for, or else one that isn't on the page yet.
    private func fitting(_ name: String) -> String { Kind.building(for: name) ?? (["wheel"] + Game.buildings.map(\.icon)).first { i in !chosen.contains { $0.icon == i } } ?? "home" }

    func add(_ typed: String) {
        let name = Game.tidy(typed, 18)
        guard !name.isEmpty else { return }
        guard !chosen.contains(where: { $0.name.lowercased() == name.lowercased() }) else { return }
        guard chosen.count < 8 else { return app.sounds.play(.reject) }
        let known = Kind.offered(besides: chosen).first { $0.name.lowercased() == name.lowercased() }
        chosen.append(Label(name: known?.name ?? name, icon: ownIcon ?? known?.icon ?? fitting(name)))
        app.sounds.play(.tap)
    }
    func controlTextDidChange(_ note: Notification) {
        guard let f = note.object as? NSTextField, page == .work, ownIcon == nil else { return }
        ownPick?.show(fitting(f.stringValue))
    }
    /// Return in the name goes on, as it does everywhere else.
    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        guard control === name, command == #selector(NSResponder.insertNewline(_:)) else { return false }
        next()
        return true
    }
    func controlTextDidEndEditing(_ note: Notification) {
        guard let f = note.object as? NSTextField, page == .work, f !== name, !f.stringValue.isEmpty else { return }
        add(f.stringValue)
        f.stringValue = ""
        DispatchQueue.main.async { [weak self] in if self?.page == .work { self?.go(to: .work) } }
    }

    /// A real timer to type into. Its minutes fly by, and leave a home behind.
    private func typing() -> Sheet {
        let demo = freshDemo(NSSize(width: 380, height: 152))
        demo.view.showsChips = false
        demo.view.question = nil
        demo.stop()
        let title = heading("Type a time"), words = note("Type 25 for 25 minutes, then press Return.")
        demo.onStart = { [weak self, weak title, weak words] in
            title?.stringValue = "Hang on to your socks!"
            words?.stringValue = "I'm speeding up this first timer. Ready?"
            self?.pip?.mood = .work
            demo.rush { self?.land() }
        }
        let later = DateFormatter()
        later.locale = Locale(identifier: "en_US_POSIX") // "pm" is what it understands
        later.dateFormat = "h:mma"
        let half = Date(timeIntervalSinceReferenceDate: ((Date().timeIntervalSinceReferenceDate + 1200) / 1800).rounded(.up) * 1800)
        let examples = NSStackView(views: ["25", "1h 30m", "until " + later.string(from: half).lowercased(), "25 draft the intro"].map { s in
            Pill(s) { [weak self] in self?.app.sounds.play(.tap); demo.fill(s) }
        })
        examples.spacing = 8
        // Pip sits on the timer.
        let pip = friend(.happy, 92), seat = NSView()
        for v in [demo.view, pip] as [NSView] { v.translatesAutoresizingMaskIntoConstraints = false; seat.addSubview(v) }
        NSLayoutConstraint.activate([demo.view.leadingAnchor.constraint(equalTo: seat.leadingAnchor), demo.view.trailingAnchor.constraint(equalTo: seat.trailingAnchor), demo.view.bottomAnchor.constraint(equalTo: seat.bottomAnchor),
                                     pip.centerXAnchor.constraint(equalTo: seat.centerXAnchor), pip.topAnchor.constraint(equalTo: seat.topAnchor), pip.bottomAnchor.constraint(equalTo: demo.view.topAnchor, constant: 5)])
        return Sheet(head: [title, words], body: [seat, examples], gap: 24)
    }

    /// The minutes are up, and the first home comes down on the island.
    private func land() {
        guard page == .build else { return }
        app.game.giveStarter()
        built = true
        go(to: .build, from: .fromRight)
        app.sounds.play(.land, after: 0.62)
    }
    private func home(_ forward: NSView) -> Sheet {
        let game = app.game, first = game.sessions.isEmpty
        let town = TownScene(game.town, best: game.best, size: NSSize(width: 500, height: 272), weather: game.weather,
                             pip: Icon.fit(150, "pip cheer" + game.wearing.joined(separator: "+")) { Pip.picture(.cheer, game.wearing) }, rising: nil, fresh: 1)
        town.onTap = { [weak self] in self?.app.sounds.play($0) }
        return Sheet(head: [heading(first ? "WE HAVE A HOUSE!" : "One more for the town"), note(first ? "I call the attic! Ten minutes of work builds the next one." : "Each session of 10 minutes or more adds a building.")],
                     body: [town, note("Come back after dark to see the windows glow.", small: true)], gap: 14, action: forward)
    }

    private weak var pip: PipView?
    private func friend(_ mood: Mood, _ side: CGFloat, _ wearing: [String]? = nil) -> PipView {
        let p = PipView(mood, wearing ?? app.game.wearing, side: side) { [app] in app.sounds.play(.pip) }
        pip = p
        return p
    }
    private func freshDemo(_ size: NSSize) -> Demo {
        let d = demo ?? Demo(app: app)
        demo = d
        d.view.theme = app.view.theme
        d.view.aim = nil
        d.resize(to: size)
        return d
    }

    /// The end: from now on the icon opens Today, and the timer moves to its corner.
    private func finish(_ seconds: Double?) {
        let middle = window.map { NSPoint(x: $0.frame.midX, y: $0.frame.midY) }
        // Seeing the welcome again brings out no timer you had put away.
        let first = !app.welcomed || !app.metPip, comes = first || seconds != nil || app.panel.isVisible
        if !app.welcomed { app.game.giveStarter(); app.game.setLabels(chosen.isEmpty ? app.game.labels : chosen) }
        app.welcomed = true
        app.metPip = true
        demo?.stop(); demo = nil
        name = nil
        window?.close()
        window = nil
        if let seconds { app.startTimer(seconds) }
        if let middle, comes { app.arrive(from: middle) }
    }

    // MARK: Words

    private func heading(_ s: String, _ size: CGFloat = 30) -> NSTextField {
        let l = NSTextField(labelWithString: s)
        l.font = roundedFont(size, .bold)
        l.alignment = .center
        l.heightAnchor.constraint(equalToConstant: size * 1.4).isActive = true // room for the tail of a "y"
        return l
    }
    private func note(_ s: String, small: Bool = false) -> NSTextField {
        let l = NSTextField(labelWithString: s)
        l.identifier = .init("note")
        l.maximumNumberOfLines = 0
        l.setContentCompressionResistancePriority(.required, for: .vertical)
        l.font = roundedFont(small ? 13 : 15, .regular)
        l.textColor = .secondaryLabelColor
        l.alignment = .center
        return l
    }
}

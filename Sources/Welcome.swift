import AppKit

/// The first thing you see. Five short pages, and something to do on each: by the end Pip is yours and your town has a home.
/// Return or the right arrow moves on, and closing it early just means it is there next time.
final class Welcome: NSObject, NSTextFieldDelegate {
    enum Page: CaseIterable { case hello, pip, build, work, day }
    /// Someone who has a town keeps the kinds of work they already made.
    private var pages: [Page] { app.welcomed ? [.hello, .pip, .build, .day] : Page.allCases }
    private var chosen: [Label] = []
    /// The practice timer has run, and the first home is up.
    private(set) var built = false

    private unowned let app: AppDelegate
    private(set) var window: QuietWindow?
    private(set) var page = Page.hello
    private(set) var demo: Demo?
    private let stage = NSView()
    private var bar: NSView?

    static let size = NSSize(width: 580, height: 520)

    init(app: AppDelegate) { self.app = app }

    func show(takeFocus: Bool, again: Bool = false) {
        let fresh = window == nil || again
        let w = window ?? build()
        let opens = !w.isVisible
        if fresh { demo?.stop(); demo = nil; built = false; go(to: .hello) } else if opens, page == .build, !built { go(to: .build) }
        w.present(takeFocus: takeFocus)
        if opens { enter() }
        if takeFocus { focus() }
    }

    /// The first moment: Pip drops in, and everything else comes up to meet it.
    private func enter() {
        guard Feel.on, let views = (stage.subviews.first as? NSStackView)?.views else { return }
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

    func go(to page: Page, from side: CATransitionSubtype? = nil) {
        guard let window else { return }
        self.page = page
        if page != .build { demo?.stop() }
        let stack = NSStackView(views: content(page))
        stack.orientation = .vertical
        stack.spacing = 14
        if let after = stack.views.first(where: { $0 is NSTextField && $0.identifier?.rawValue == "note" }) { stack.setCustomSpacing(24, after: after) }
        if page != .hello, page != .day, stack.views.count > 2 { stack.setCustomSpacing(22, after: stack.views[stack.views.count - 2]) }
        stack.translatesAutoresizingMaskIntoConstraints = false
        stage.subviews.forEach { $0.removeFromSuperview() }
        stage.addSubview(stack)
        NSLayoutConstraint.activate([stack.centerXAnchor.constraint(equalTo: stage.centerXAnchor),
                                     stack.centerYAnchor.constraint(equalTo: stage.centerYAnchor, constant: 6)])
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

    private func focus() {
        if page == .build, !built, demo?.model.phase == .input, let field = demo?.view.field { window?.makeFirstResponder(field) }
    }

    /// Back, where you are, and a way to skip ahead.
    private func bottomBar() -> NSView {
        let v = NSView(frame: NSRect(x: 0, y: 16, width: Self.size.width, height: 26))
        let dots = NSStackView(views: pages.map { p in
            let d = NSImageView(image: symbol("circle.fill", 6, .regular, p == page ? accent : .tertiaryLabelColor)!)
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

    private func content(_ page: Page) -> [NSView] {
        func forward(_ title: String) -> BubbleButton { BubbleButton(title) { [weak self] in self?.next() } }
        switch page {
        case .hello:
            let pip = friend(.hello, 210)
            if window?.isVisible == true { DispatchQueue.main.async { pip.hop() } }
            return [pip, heading("Hi, I'm Pip!", 34), note("I'll sit with you while you work."), forward("Hi, Pip")]

        case .pip:
            let dots = ToneDot.row(app)  { [weak self] in
                guard let self else { return }
                go(to: .pip)
                pip?.hop()
            }
            return [friend(.happy, 210), heading("Make me yours"), dots, forward("That's you")]

        case .build:
            return built ? home(forward("Next")) : typing()

        case .work:
            let made = chosen.filter { !Self.work.contains($0) }
            let tiles = NSStackView(views: (Self.work.dropLast(made.count) + made).map { l in
                WorkTile(l, on: chosen.contains(l)) { [weak self] in
                    guard let self else { return }
                    if let i = chosen.firstIndex(of: l) { chosen.remove(at: i) } else { chosen.append(l) }
                    app.sounds.play(.tap)
                    go(to: .work)
                }
            })
            tiles.spacing = 4
            let own = NSTextField()
            own.placeholderString = "Something else"
            own.font = .systemFont(ofSize: 14)
            own.bezelStyle = .roundedBezel
            own.alignment = .center
            own.delegate = self
            own.setAccessibilityLabel("Something else you work on")
            own.widthAnchor.constraint(equalToConstant: 190).isActive = true
            return [heading("What do you work on?"), note("Each one builds something different."), tiles, own, forward("Next")]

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
            return [heading("How big is today?"), days, note("Tap some minutes and we're off."),
                    bubbles, BubbleButton("Maybe later", filled: false) { [weak self] in self?.app.sounds.play(.tap); self?.finish(nil) }]
        }
    }

    /// What there is to pick from, and the building each one puts up.
    static let work = [Label(name: "School", icon: "school"), Label(name: "Work", icon: "tower"), Label(name: "Business", icon: "shop"),
                       Label(name: "Projects", icon: "cabin"), Label(name: "Creative", icon: "lighthouse"), Label(name: "Personal", icon: "home")]

    /// Your own kind of work takes the place of the last ones on offer.
    func add(_ typed: String) {
        let name = String(typed.trimmingCharacters(in: .whitespacesAndNewlines).prefix(18))
        guard !name.isEmpty else { return }
        if let known = Self.work.first(where: { $0.name.lowercased() == name.lowercased() }) { if !chosen.contains(known) { chosen.append(known) } }
        else if !chosen.contains(where: { $0.name.lowercased() == name.lowercased() }) {
            let made = chosen.filter { !Self.work.contains($0) }.count
            guard made < 3 else { return }
            chosen.append(Label(name: name, icon: ["bank", "hall", "home"][made]))
        }
        app.sounds.play(.tap)
    }
    func controlTextDidEndEditing(_ note: Notification) {
        guard let f = note.object as? NSTextField, page == .work, !f.stringValue.isEmpty else { return }
        add(f.stringValue)
        f.stringValue = ""
        DispatchQueue.main.async { [weak self] in if self?.page == .work { self?.go(to: .work) } }
    }

    /// A real timer to type into. Its minutes fly by, and leave a home behind.
    private func typing() -> [NSView] {
        let demo = freshDemo(NSSize(width: 330, height: 132))
        demo.view.showsChips = false
        demo.view.question = nil
        demo.stop()
        let title = heading("Type a time"), words = note("Say it however you like, then press Return.")
        demo.onStart = { [weak self, weak title, weak words] in
            title?.stringValue = "Get to work"
            words?.stringValue = "I'll speed this one up."
            demo.rush { self?.land() }
        }
        let later = DateFormatter()
        later.locale = Locale(identifier: "en_US_POSIX") // "pm" is what it understands
        later.dateFormat = "h:mma"
        let half = Date(timeIntervalSinceReferenceDate: ((Date().timeIntervalSinceReferenceDate + 1200) / 1800).rounded(.up) * 1800)
        let examples = NSStackView(views: ["25", "1h 30m", "until " + later.string(from: half).lowercased(), "25 outline the essay"].map { s in
            Pill(s) { [weak self] in self?.app.sounds.play(.tap); demo.fill(s) }
        })
        examples.spacing = 8
        return [title, words, demo.view, examples]
    }

    /// The minutes are up, and the first home comes down on the island.
    private func land() {
        guard page == .build else { return }
        app.game.giveStarter()
        built = true
        go(to: .build, from: .fromRight)
        app.sounds.play(.land, after: 0.62)
    }
    private func home(_ forward: NSView) -> [NSView] {
        let game = app.game, first = game.sessions.isEmpty
        let town = TownScene(game.town, best: game.best, size: NSSize(width: 480, height: 270), weather: Weather(holiday: game.holiday),
                             pip: Icon.fit(150, "pip cheer" + game.wearing.joined(separator: "+")) { Pip.picture(.cheer, game.wearing) }, rising: nil, fresh: 1)
        town.onTap = { [weak self] in self?.app.sounds.play($0) }
        return [heading(first ? "Your first home" : "One more for the town"), note(first ? "Every session builds one. This one's on me." : "Every session of 10 minutes or more builds one."), town, forward]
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
    private func note(_ s: String) -> NSTextField {
        let l = NSTextField(labelWithString: s)
        l.identifier = .init("note")
        l.maximumNumberOfLines = 0
        l.setContentCompressionResistancePriority(.required, for: .vertical)
        l.font = roundedFont(15, .regular)
        l.textColor = .secondaryLabelColor
        l.alignment = .center
        return l
    }
}

import AppKit

/// The first thing you see. Five short pages, and something to do on each: by the end Pip is yours and your town has a home.
/// Return or the right arrow moves on, and closing it early just means it is there next time.
final class Welcome {
    enum Page: CaseIterable { case hello, pip, build, work, day }
    /// Someone who has a town keeps the kinds of work they already made.
    private var pages: [Page] { app.welcomed ? [.hello, .pip, .build, .day] : Page.allCases }
    private var chosen: [Label] = []
    /// The practice timer has run, and the first home is up.
    private var built = false

    private unowned let app: AppDelegate
    private(set) var window: QuietWindow?
    private(set) var page = Page.hello
    private var demo: Demo?
    private let stage = NSView()
    private var bar: NSView?

    static let size = NSSize(width: 580, height: 520)

    init(app: AppDelegate) { self.app = app }

    func show(takeFocus: Bool, again: Bool = false) {
        let fresh = window == nil || again
        let w = window ?? build()
        if fresh { demo?.stop(); demo = nil; built = false; go(to: .hello) }
        let opens = !w.isVisible
        w.present(takeFocus: takeFocus)
        if opens { enter() }
        if takeFocus { focus() }
    }

    /// The first moment: Pip drops in, and everything else comes up to meet it.
    private func enter() {
        guard Feel.on, let views = (stage.subviews.first as? NSStackView)?.views else { return }
        guard page == .hello, let pip = views.first as? PipView else { return Feel.enter(views + [bar].compactMap { $0 }) }
        pip.fall(from: 330)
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
            let d = NSImageView(image: symbol("circle.fill", 6, .regular, p == page ? coral : .tertiaryLabelColor)!)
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
            return [friend(.happy, 210), heading("Make me yours"), note("Pick a color. Outfits come later."), dots, forward("That's you")]

        case .build:
            return built ? home(forward("Next")) : typing()

        case .work:
            let tiles = NSStackView(views: Self.work.map { l in
                WorkTile(l, on: chosen.contains(l)) { [weak self] in
                    guard let self else { return }
                    if let i = chosen.firstIndex(of: l) { chosen.remove(at: i) } else { chosen.append(l) }
                    app.sounds.play(.tap)
                    go(to: .work)
                }
            })
            tiles.spacing = 4
            return [heading("What do you work on?"), note("Pick a few. Each one builds something different."), tiles, forward("Next")]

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
            return [heading("How big is today?"), days, note("Tap some minutes and we're off.\n⌃⌥T brings me up from anywhere."),
                    bubbles, BubbleButton("Maybe later", filled: false) { [weak self] in self?.app.sounds.play(.tap); self?.finish(nil) }]
        }
    }

    /// What there is to pick from, and the building each one puts up.
    static let work = [Label(name: "School", icon: "school"), Label(name: "Work", icon: "tower"), Label(name: "Recruiting", icon: "bank"),
                       Label(name: "Side project", icon: "cabin"), Label(name: "Writing", icon: "lighthouse"), Label(name: "Personal", icon: "home")]

    /// A real timer to type into. Its minutes fly by, and leave a home behind.
    private func typing() -> [NSView] {
        let demo = freshDemo(NSSize(width: 330, height: 132))
        demo.view.showsChips = false
        demo.view.question = nil
        if demo.model.hasTimer { demo.model.reset() }
        let title = heading("Type a time"), words = note("Say it however you like, then press Return.")
        demo.onStart = { [weak self, weak title, weak words] in
            title?.stringValue = "Get to work"
            words?.stringValue = "I'll speed this one up."
            demo.rush { self?.land() }
        }
        demo.onEmptyReturn = {}
        let later = DateFormatter()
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
        guard page == .build, window != nil else { return }
        app.game.giveStarter()
        built = true
        go(to: .build, from: .fromRight)
        app.sounds.play(.land, after: 0.62)
    }
    /// For taking pictures.
    func showHome() { go(to: .build); land() }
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
        if !app.welcomed { app.game.giveStarter(); app.game.setLabels(chosen.isEmpty ? app.game.labels : chosen) }
        app.welcomed = true
        app.metPip = true
        demo?.stop(); demo = nil
        window?.close()
        window = nil
        if let seconds { app.startTimer(seconds) }
        if let middle { app.arrive(from: middle) }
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

/// A real timer inside the welcome. It understands the same words and has the same buttons, but nothing is saved.
final class Demo: TimerViewDelegate {
    let model = TimerModel.demo()
    let view: TimerView
    var onStart: () -> Void = {}, onEmptyReturn: () -> Void = {}
    private let app: AppDelegate
    private var width: NSLayoutConstraint!, height: NSLayoutConstraint!

    init(app: AppDelegate) {
        self.app = app
        view = TimerView(model: model, theme: app.view.theme, frame: NSRect(x: 0, y: 0, width: 330, height: 132))
        width = view.widthAnchor.constraint(equalToConstant: 330)
        height = view.heightAnchor.constraint(equalToConstant: 132)
        view.delegate = self
        model.onChange = { [weak self] in self?.view.refresh() }
        model.onFinish = { [weak self] in self?.view.refresh(); app.sounds.playAlarm() }
    }

    func resize(to size: NSSize) {
        view.removeFromSuperview()
        view.appearance = NSAppearance(named: view.theme.isLight ? .aqua : .darkAqua)
        view.setFrameSize(size)
        width.constant = size.width; height.constant = size.height
        width.isActive = true; height.isActive = true
        view.field.stringValue = ""
        view.refresh()
    }
    func fill(_ s: String) {
        if model.hasTimer { model.reset() }
        view.window?.makeFirstResponder(view.field)
        view.field.stringValue = s
        view.field.currentEditor()?.selectedRange = NSRange(location: s.count, length: 0)
        view.refresh()
    }
    private var rushing: Timer?
    /// Lets the minutes fly by, then says so.
    func rush(_ done: @escaping () -> Void) {
        rushing?.invalidate()
        let step = model.remaining / 44
        var n = -14 // a moment to see it start
        rushing = Timer.scheduledTimer(withTimeInterval: 1 / 30, repeats: true) { [weak self] t in
            guard let self, model.running else { return t.invalidate() }
            n += 1
            guard n > 0 else { return }
            if n < 44 { model.add(-step); if n % 6 == 0 { app.sounds.play(.up) } } else { t.invalidate(); model.reset(); done() }
        }
    }
    func stop() { rushing?.invalidate(); if model.finished { app.sounds.stopAlarm() }; model.reset() }

    func submit(_ text: String) {
        if text.trimmingCharacters(in: .whitespaces).isEmpty { return onEmptyReturn() }
        let split = splitAim(text, app.game), rest = split?.time ?? app.game.purpose(in: text)?.1 ?? text
        view.aim = split?.aim
        switch rest.isEmpty ? Request.run(1500, exact: false) : understand(rest) {
        case .run(let d, let exact): begin(d, exact)
        case .until(let d): begin(d, false)
        case .add(let d) where d > 0: begin(d, false)
        default: app.sounds.play(.reject); view.field.currentEditor()?.selectAll(nil)
        }
    }
    private func begin(_ d: Double, _ exact: Bool) {
        view.window?.makeFirstResponder(nil)
        view.field.stringValue = ""
        model.start(d, remember: false, exact: exact)
        app.sounds.play(.start)
        onStart()
    }
    func describe(_ typed: String) -> String { let (words, icon) = app.explain(typed); view.noteIcon = icon; return words }
    func startTimer(_ seconds: Double) { begin(seconds, false) }
    func focusInput() { app.sounds.play(.tap); if model.finished { model.reset() }; model.editing = true; view.window?.makeFirstResponder(view.field); view.refresh() }
    func cancelInput() { view.field.stringValue = ""; view.window?.makeFirstResponder(nil); if model.hasTimer { model.editing = false } }
    func togglePause() { let was = model.running; model.togglePause(); app.sounds.play(was ? .pause : .start) }
    func addTime(_ seconds: Double, scrolling: Bool) { model.add(seconds); app.sounds.play(scrolling ? (seconds > 0 ? .up : .down) : .tap) }
    func resetTimer() { model.reset(); app.sounds.play(.stop) }
    func hideTimer() { view.isHidden.toggle(); app.sounds.play(view.isHidden ? .hide : .show) }
    func stopAlarm() { app.sounds.stopAlarm(); model.reset(); app.sounds.play(.stop) }
    func startAgain() { app.sounds.stopAlarm(); begin(1500, false) }
    /// Shows what a no does: Pip waits, and carries on once you are back.
    func answer(_ work: Bool) {
        app.sounds.play(.tap)
        if view.ask == .halfway {
            view.ask = nil
            if !work { model.add(Aims.last - model.remaining); view.aim = "5 more, then move on" }
            return
        }
        view.question = nil
        guard !work else { return }
        model.hold()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, model.held else { return }
            model.unhold(); app.sounds.play(.start)
        }
    }
    func stepped(up: Bool) { app.sounds.play(up ? .up : .down) }
    func released() { app.sounds.play(.release) }
    // The example stays where it is.
    func windowMoved() {}
    func windowResized() {}
    func resize(edges: Edges, from start: NSRect, by delta: NSSize, keepShape: Bool) {}
    func scale(by factor: CGFloat) {}
}

/// An example you can tap to fill in.
final class Pill: NSButton {
    private let press: () -> Void
    init(_ title: String, press: @escaping () -> Void) {
        self.press = press
        super.init(frame: .zero)
        self.title = title
        isBordered = false
        focusRingType = .none
        refusesFirstResponder = true
        target = self
        action = #selector(fire)
        widthAnchor.constraint(equalToConstant: ceil(words.size().width) + 26).isActive = true
        heightAnchor.constraint(equalToConstant: 30).isActive = true
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func fire() { tick(); press() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    private var words: NSAttributedString {
        NSAttributedString(string: title, attributes: [.font: roundedFont(13, .medium), .foregroundColor: NSColor.labelColor])
    }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.labelColor.withAlphaComponent(isHighlighted ? 0.14 : 0.06).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 15, yRadius: 15).fill()
        let w = words, s = w.size()
        w.draw(at: NSPoint(x: (bounds.width - s.width) / 2, y: (bounds.height - s.height) / 2))
    }
}

/// A color for Pip.
final class ToneDot: SoftButton {
    override var swell: CGFloat { 1.14 }
    let tone: Pip.Tone
    private let on: Bool, press: () -> Void
    init(_ tone: Pip.Tone, on: Bool, press: @escaping () -> Void) {
        self.tone = tone; self.on = on; self.press = press
        super.init(frame: .zero)
        title = tone.rawValue
        isBordered = false
        focusRingType = .none
        refusesFirstResponder = true
        target = self
        action = #selector(fire)
        setAccessibilityLabel(tone.rawValue.capitalized + (on ? ", chosen" : ""))
        widthAnchor.constraint(equalToConstant: 36).isActive = true
        heightAnchor.constraint(equalToConstant: 36).isActive = true
    }
    required init?(coder: NSCoder) { fatalError() }
    static func row(_ app: AppDelegate, _ then: @escaping () -> Void) -> NSStackView {
        let v = NSStackView(views: Pip.Tone.allCases.map { t in
            ToneDot(t, on: t == app.game.tone) { app.game.tone = t; app.dressPip(); app.sounds.play(.pip); then() }
        })
        v.spacing = 10
        return v
    }
    @objc private func fire() { tick(); press() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func draw(_ dirtyRect: NSRect) {
        let c = tone.color, r = bounds.insetBy(dx: 6, dy: 6)
        NSGradient(starting: c.blended(withFraction: 0.35, of: .white)!, ending: c)!.draw(in: NSBezierPath(ovalIn: r), angle: isFlipped ? 90 : -90)
        guard on else { return }
        c.setStroke()
        let ring = NSBezierPath(ovalIn: bounds.insetBy(dx: 2, dy: 2)); ring.lineWidth = 2; ring.stroke()
    }
}

/// A kind of work and the building it puts up. Pick as many as you like.
final class WorkTile: SoftButton {
    private let icon: String, on: Bool, press: () -> Void
    init(_ l: Label, on: Bool, press: @escaping () -> Void) {
        icon = l.icon; self.on = on; self.press = press
        super.init(frame: .zero)
        title = l.name
        isBordered = false
        focusRingType = .none
        refusesFirstResponder = true
        target = self
        action = #selector(fire)
        setAccessibilityLabel(l.name + (on ? ", chosen" : ""))
        widthAnchor.constraint(equalToConstant: 86).isActive = true
        heightAnchor.constraint(equalToConstant: 112).isActive = true
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func fire() { tick(); press() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override var isFlipped: Bool { false }
    override func draw(_ dirtyRect: NSRect) {
        if on { coral.withAlphaComponent(0.13).setFill(); NSBezierPath(roundedRect: bounds, xRadius: 18, yRadius: 18).fill() }
        Icon.image(icon).draw(in: NSRect(x: 5, y: 32, width: 76, height: 76), alpha: 1)
        let a = NSAttributedString(string: title, attributes: [.font: roundedFont(13, .semibold), .foregroundColor: on ? coral : NSColor.labelColor])
        a.draw(at: NSPoint(x: (bounds.width - a.size().width) / 2, y: 13))
    }
}

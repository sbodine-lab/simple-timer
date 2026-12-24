import AppKit

/// The first thing you see. Eight short pages with a real, working timer to play with.
/// Return or the right arrow moves on, and closing it early just means it is there next time.
final class Welcome {
    enum Page: CaseIterable { case hello, type, keys, outfit, day, gifts, task, ready }
    /// Someone who knows the timer already only meets Pip.
    private var pages: [Page] { app.welcomed && !again ? [.hello, .day, .gifts, .task, .ready] : Page.allCases }
    private var again = false
    /// What Pip has on while you try the presents.
    private var trying = "bow"

    private unowned let app: AppDelegate
    private(set) var window: QuietWindow?
    private(set) var page = Page.hello
    private var tiles: [ThemeTile] = []
    private var demo: Demo?
    private let stage = NSView()
    private var bar: NSView?
    private var keys: [KeyTile] = []

    static let size = NSSize(width: 580, height: 520)

    init(app: AppDelegate) { self.app = app }

    func show(takeFocus: Bool, again: Bool = false) {
        let fresh = window == nil || again
        if fresh { self.again = again }
        let w = window ?? build()
        if fresh { demo?.stop(); demo = nil; go(to: .hello) }
        w.present(takeFocus: takeFocus)
        if takeFocus { focus() }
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
            if page == .outfit { if let t = app.view.theme.neighbour(step) { pick(t) } }
            else if step == 1 { next() } else if step == -1 { back() }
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
        keys = []
        let stack = NSStackView(views: content(page))
        stack.orientation = .vertical
        stack.spacing = 14
        if let after = stack.views.first(where: { $0 is NSTextField && $0.identifier?.rawValue == "note" }) { stack.setCustomSpacing(24, after: after) }
        if page != .hello, page != .ready { stack.setCustomSpacing(22, after: stack.views[stack.views.count - 2]) }
        stack.translatesAutoresizingMaskIntoConstraints = false
        stage.subviews.forEach { $0.removeFromSuperview() }
        stage.addSubview(stack)
        NSLayoutConstraint.activate([stack.centerXAnchor.constraint(equalTo: stage.centerXAnchor),
                                     stack.centerYAnchor.constraint(equalTo: stage.centerYAnchor, constant: 6)])
        if let side, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            let t = CATransition()
            t.type = .push; t.subtype = side; t.duration = 0.24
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
        if page == .type, demo?.model.phase == .input, let field = demo?.view.field { window?.makeFirstResponder(field) }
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
        if page != .ready { link("Skip", true) { [weak self] in self?.app.sounds.play(.tap); self?.go(to: .ready, from: .fromRight) } }
        return v
    }

    // MARK: Pages

    private func content(_ page: Page) -> [NSView] {
        let forward = BubbleButton(page == .hello ? "Let's go" : "Next") { [weak self] in self?.next() }
        switch page {
        case .hello:
            let pip = friend(.hello, 210)
            DispatchQueue.main.async { pip.hop() }
            return [pip, heading("Hi, I'm Pip!", 34), note("I'm a little clock who keeps you company\nwhile you get things done."), forward]

        case .type:
            let demo = freshDemo(NSSize(width: 330, height: 132))
            demo.view.showsChips = false
            demo.view.question = nil
            if demo.model.hasTimer { demo.model.reset() }
            let title = heading("Just type a time")
            let words = note("Say it however you like, then press Return.\nAdd something to finish, and I'll check how it's going.")
            demo.onStart = { [weak title, weak words] in title?.stringValue = "Just like that"; words?.stringValue = demo.view.aim == nil ? "Type anything, any way. I'll work it out." : "Halfway, I'll ask if you're on track. If you're stuck, we wrap up and\nmove on. Finish it, and its home gets a flag." }
            demo.onEmptyReturn = { [weak self] in self?.next() }
            let later = DateFormatter()
            later.dateFormat = "h:mma"
            let half = Date(timeIntervalSinceReferenceDate: ((Date().timeIntervalSinceReferenceDate + 1200) / 1800).rounded(.up) * 1800)
            let examples = NSStackView(views: ["25", "1h 30m", "until " + later.string(from: half).lowercased(), "25 outline the essay"].map { s in
                Pill(s) { [weak self] in self?.app.sounds.play(.tap); demo.fill(s) }
            })
            examples.spacing = 8
            return [title, words, demo.view, examples, forward]

        case .keys:
            let demo = freshDemo(NSSize(width: 176, height: 72))
            demo.view.showsChips = true
            demo.view.question = nil
            demo.view.wearing = app.game.wearing
            demo.model.start(1500, remember: false)
            demo.view.isHidden = false
            let desk = Desk(demo.view)
            keys = Key.allCases.map { k in KeyTile(k) { [weak self] in self?.use(k) } }
            let row = NSStackView(views: keys)
            row.spacing = 10
            return [heading("Always in reach"), note("I float above everything. Click me to pause,\nand scroll on me to change the time."), desk, row, forward]

        case .outfit:
            tiles = Theme.allCases.map { t in ThemeTile(t) { [weak self] in self?.pick(t) } }
            tiles.forEach { $0.isChosen = $0.theme == app.view.theme }
            return [heading("Pick an outfit"), note("Change it whenever you like."), ThemeTile.grid(tiles), forward]

        case .day:
            let game = app.game
            let days = NSStackView(views: DaySize.allCases.map { d in
                DayTile(d, on: d == game.size) { [weak self] in
                    game.size = d
                    self?.go(to: .day)
                    self?.build(first: true)
                }
            })
            days.spacing = 8
            let first = Session(at: Date(), seconds: 1500, label: "Personal", icon: "home")
            let street = StreetView([first], plots: game.size.rawValue - 1, prize: nil, width: 480, oneRow: true)
            self.street = street
            return [heading("Let's build a town"), note("Every session of 10 minutes or more puts up a home,\nand it stays forever. How many today?"), days, street, forward]

        case .gifts:
            let pip = friend(.cheer, 160, [trying])
            let tiles = NSStackView(views: Gift.all.prefix(6).map { g in
                GiftTile(g, has: true, on: g.id == trying) { [weak self] in
                    self?.trying = g.id
                    self?.app.sounds.play(.tap)
                    self?.go(to: .gifts)
                    self?.pip?.hop()
                }
            })
            tiles.spacing = 6
            return [heading("Presents for Pip"), note("The more sessions you finish, the more I get to wear.\nThe first one comes after just one session."), pip, tiles,
                    small("Finish the day's sessions to keep a streak. One day off a week is free."), forward]

        case .task:
            let demo = freshDemo(NSSize(width: 230, height: 96))
            demo.model.start(1500, remember: false)
            demo.view.isHidden = false
            demo.view.wearing = app.game.wearing
            demo.view.question = "YouTube"
            let yes = BubbleButton("Keep me on task") { [weak self] in self?.app.setFocus(true); self?.next() }
            let no = BubbleButton("Not now", filled: false) { [weak self] in self?.app.setFocus(false); self?.next() }
            return [heading("Drifting off?"), note("If you wander to YouTube or Instagram, I'll ask.\nSay no, and I'll carry you right back to your work."), Desk(demo.view),
                    small("Everything else counts as work. Your Mac will ask if I may see which website\nis in front. I only look during a session, and nothing leaves your Mac."), yes, no]

        case .ready:
            demo?.stop()
            let bubbles = NSStackView(views: presetMinutes.prefix(3).map { m in
                BubbleButton("\(m)", big: true) { [weak self] in self?.finish(Double(m) * 60) }
            })
            bubbles.spacing = 16
            return [friend(.happy, 130), heading("Ready, set…"), note("Tap some minutes to start.\nClick my icon any time to see your day."),
                    bubbles, BubbleButton("Maybe later", filled: false) { [weak self] in self?.app.sounds.play(.tap); self?.finish(nil) }]
        }
    }

    private weak var pip: PipView?
    private func friend(_ mood: Mood, _ side: CGFloat, _ wearing: [String]? = nil) -> PipView {
        let p = PipView(mood, wearing ?? app.game.wearing, side: side) { [app] in app.sounds.play(.pip) }
        pip = p
        return p
    }
    private func small(_ s: String) -> NSTextField {
        let l = NSTextField(labelWithString: s)
        l.font = .systemFont(ofSize: 12)
        l.textColor = .secondaryLabelColor
        l.alignment = .center
        l.maximumNumberOfLines = 0
        return l
    }

    private weak var street: StreetView?
    /// Drops the example house onto its plot.
    private func build(first: Bool) {
        street?.celebrate(all: false)
        app.sounds.play(.land, after: 0.1)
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
        app.welcomed = true
        app.metPip = true
        again = false
        demo?.stop(); demo = nil
        window?.close()
        window = nil
        if let seconds { app.startTimer(seconds) }
        if let middle { app.arrive(from: middle) }
    }

    private func pick(_ theme: Theme) {
        app.setTheme(theme)
        tiles.forEach { $0.isChosen = $0.theme == theme }
    }

    // MARK: Shortcuts

    enum Key: String, CaseIterable {
        case new = "T", pause = "P", hide = "H"
        var title: String { switch self { case .new: "New time"; case .pause: "Pause"; case .hide: "Hide or show" } }
    }

    /// While the shortcuts page is in front, the real shortcuts work on the example.
    func tried(_ key: Key) -> Bool {
        guard page == .keys, let window, window.isVisible, window.isKeyWindow else { return false }
        keys.first { $0.key == key }?.flash()
        use(key)
        return true
    }

    private func use(_ key: Key) {
        guard let demo else { return }
        switch key {
        case .new: demo.view.isHidden = false; demo.focusInput()
        case .pause:
            demo.view.isHidden = false
            if demo.model.phase != .timer { demo.model.start(1500, remember: false); app.sounds.play(.start) } else { demo.togglePause() }
        case .hide: demo.hideTimer()
        }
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
    func stop() { if model.finished { app.sounds.stopAlarm() }; model.reset() }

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

/// One shortcut, drawn as three little keys. Press it here or on the keyboard.
final class KeyTile: NSButton {
    let key: Welcome.Key
    private let press: () -> Void
    private var lit = false { didSet { needsDisplay = true } }
    init(_ key: Welcome.Key, press: @escaping () -> Void) {
        self.key = key; self.press = press
        super.init(frame: .zero)
        title = key.title
        isBordered = false
        focusRingType = .none
        refusesFirstResponder = true
        target = self
        action = #selector(fire)
        setAccessibilityLabel("\(key.title), Control Option \(key.rawValue)")
        widthAnchor.constraint(equalToConstant: 134).isActive = true
        heightAnchor.constraint(equalToConstant: 66).isActive = true
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func fire() { tick(); press() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override var isFlipped: Bool { false }
    func flash() {
        lit = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { [weak self] in self?.lit = false }
    }
    override func draw(_ dirtyRect: NSRect) {
        let down = lit || isHighlighted
        for (i, s) in ["⌃", "⌥", key.rawValue].enumerated() {
            let r = NSRect(x: bounds.midX - 49 + CGFloat(i) * 34, y: down ? 27 : 29, width: 30, height: 30)
            if !down {
                NSColor.labelColor.withAlphaComponent(0.16).setFill()
                NSBezierPath(roundedRect: r.offsetBy(dx: 0, dy: -2), xRadius: 8, yRadius: 8).fill()
            }
            (down ? coral : NSColor.controlBackgroundColor).setFill()
            let cap = NSBezierPath(roundedRect: r, xRadius: 8, yRadius: 8)
            cap.fill()
            if !down { NSColor.labelColor.withAlphaComponent(0.14).setStroke(); cap.lineWidth = 1; cap.stroke() }
            let a = NSAttributedString(string: s, attributes: [.font: roundedFont(14, .semibold), .foregroundColor: down ? NSColor.white : .labelColor])
            a.draw(at: NSPoint(x: r.midX - a.size().width / 2, y: r.midY - a.size().height / 2))
        }
        let a = NSAttributedString(string: title, attributes: [.font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor.secondaryLabelColor])
        a.draw(at: NSPoint(x: bounds.midX - a.size().width / 2, y: 4))
    }
}

/// A pretend screen with a document on it and the timer floating in its corner.
final class Desk: NSView {
    init(_ timer: NSView) {
        super.init(frame: .zero)
        addSubview(timer)
        timer.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 430), heightAnchor.constraint(equalToConstant: 170),
            timer.topAnchor.constraint(equalTo: topAnchor, constant: 14), timer.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
        ])
    }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ dirtyRect: NSRect) {
        let ink = NSColor.labelColor
        let screen = NSBezierPath(roundedRect: bounds, xRadius: 20, yRadius: 20)
        coral.withAlphaComponent(0.10).setFill()
        screen.fill()
        NSGraphicsContext.saveGraphicsState()
        screen.addClip()
        let page = NSRect(x: 46, y: -20, width: 270, height: 152)
        NSColor.textBackgroundColor.setFill()
        NSBezierPath(roundedRect: page, xRadius: 12, yRadius: 12).fill()
        for i in 0..<3 {
            ink.withAlphaComponent(0.14).setFill()
            NSBezierPath(ovalIn: NSRect(x: page.minX + 14 + CGFloat(i) * 12, y: page.maxY - 20, width: 7, height: 7)).fill()
        }
        for (i, w) in [120.0, 214, 196, 226, 150].enumerated() {
            ink.withAlphaComponent(i == 0 ? 0.16 : 0.08).setFill()
            NSBezierPath(roundedRect: NSRect(x: page.minX + 20, y: page.maxY - 48 - CGFloat(i) * 20, width: w, height: i == 0 ? 9 : 7), xRadius: 4, yRadius: 4).fill()
        }
        NSGraphicsContext.restoreGraphicsState()
    }
}

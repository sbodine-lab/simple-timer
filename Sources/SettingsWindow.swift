import AppKit
import ServiceManagement

/// The one settings window: pick a look, a size and a few habits. Everything applies at once.
final class SettingsWindow: NSObject, NSTextFieldDelegate, NSMenuDelegate {
    private unowned let app: AppDelegate
    private(set) var window: QuietWindow?
    private var tiles: [ThemeTile] = []
    private let size = NSSegmentedControl(labels: AppDelegate.sizes.map(\.0), trackingMode: .selectOne, target: nil, action: nil)
    private let alarm = NSSegmentedControl(labels: Alarm.allCases.map(\.title) + ["None"], trackingMode: .selectOne, target: nil, action: nil)
    private let holiday = NSSegmentedControl(labels: Holiday.Choice.allCases.map(\.title), trackingMode: .selectOne, target: nil, action: nil)
    private let presets = NSTextField()
    private let places = NSPopUpButton()
    private let shelf = NSStackView()
    private var stocked = ""
    private let blocked = NSTextField(), words = NSTextField()
    private let when = NSSegmentedControl(labels: ["Always", "During sessions"], trackingMode: .selectOne, target: nil, action: nil)
    /// The rest, for once in a while.
    private var more = false
    private var switches: [(NSSwitch, get: () -> Bool, set: (Bool) -> Void)] = []

    init(app: AppDelegate) { self.app = app }

    func show(takeFocus: Bool) {
        if window?.isVisible != true { more = false }
        let w = window ?? build()
        refresh()
        w.present(takeFocus: takeFocus)
    }

    /// Shows what is true now, in case it was changed from a menu.
    func refresh() {
        guard window != nil else { return }
        stock()
        tiles.forEach { $0.isChosen = $0.theme == app.view.theme }
        let now = app.panel.frame.size
        for c in [size, alarm, holiday, when] { c.selectedSegmentBezelColor = accent }
        size.selectedSegment = AppDelegate.sizes.firstIndex { abs($0.1.width - now.width) < 2 && abs($0.1.height - now.height) < 2 } ?? -1
        alarm.selectedSegment = app.sounds.alarm.flatMap(Alarm.allCases.firstIndex) ?? Alarm.allCases.count
        holiday.selectedSegment = app.game.holidays.rawValue
        if presets.currentEditor() == nil { presets.stringValue = presetMinutes.map(String.init).joined(separator: ", ") }
        if blocked.currentEditor() == nil { blocked.stringValue = app.blocker.sites.joined(separator: ", ") }
        if words.currentEditor() == nil { words.stringValue = app.blocker.words }
        when.selectedSegment = app.blocker.always ? 0 : 1
        menuNeedsUpdate(places.menu!)
        for (control, get, _) in switches { control.state = get() ? .on : .off }
        tuck()
    }

    // MARK: Themes

    /// Fills the shelf: the ones always there, this week's two with a word about them, and the ones you have kept.
    private func stock() {
        let t = app.themes, kept = app.weekly.kept, now = "\(t) \(kept)"
        guard now != stocked else { return }
        stocked = now
        func tile(_ theme: Theme) -> ThemeTile { ThemeTile(theme, yours: t.week.contains(theme) && kept.contains(theme)) { [weak self] in self?.app.setTheme(theme) } }
        let always = t.always.map(tile), week = t.week.map(tile), mine = t.mine.map(tile), have = t.week.filter(kept.contains).count
        let name = NSTextField(labelWithString: Weekly.now(app.game.now()).name), about = NSTextField(wrappingLabelWithString: "Here through Sunday. " + (have == 0 ? "Finish a session with one and it's yours." : have == 1 ? "One is yours. A session with the other keeps it too." : "Both are yours."))
        name.font = roundedFont(15, .semibold)
        about.font = .systemFont(ofSize: 12); about.textColor = .secondaryLabelColor; about.isSelectable = false
        about.preferredMaxLayoutWidth = 200
        let words = NSStackView(views: [name, about])
        words.orientation = .vertical; words.alignment = .leading; words.spacing = 3
        let row = NSStackView(views: [ThemeTile.grid(week), words])
        row.spacing = 16; row.alignment = .top
        words.topAnchor.constraint(equalTo: row.topAnchor, constant: 4).isActive = true
        words.widthAnchor.constraint(equalToConstant: ThemeTile.width * 2 + 8 - row.spacing).isActive = true // so the two tiles sit in the first two columns
        shelf.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for v in [ThemeTile.grid(always), row] + (mine.isEmpty ? [] : [ThemeTile.grid(mine)]) { shelf.addArrangedSubview(v) }
        tiles = always + week + mine
    }

    // MARK: Building

    private func build() -> QuietWindow {
        let w = QuietWindow()
        window = w
        w.onArrow = { [weak self] step in
            guard let self, let i = tiles.firstIndex(where: \.isChosen), tiles.indices.contains(i + step) else { return }
            app.setTheme(tiles[i + step].theme)
        }

        shelf.orientation = .vertical
        shelf.alignment = .leading
        shelf.spacing = 16
        shelf.widthAnchor.constraint(equalToConstant: ThemeTile.width * 4 + 12).isActive = true

        holiday.target = self
        holiday.action = #selector(holidayPicked)
        holiday.toolTip = "Pip and the town dress up for the holidays"
        holiday.setAccessibilityLabel("Holidays")
        size.target = self
        size.action = #selector(sizePicked)
        size.setAccessibilityLabel("Size")
        alarm.target = self
        alarm.action = #selector(alarmPicked)
        alarm.toolTip = "Click one to hear it"
        alarm.setAccessibilityLabel("Alarm sound")
        for f in [presets, blocked, words] {
            f.delegate = self
            f.isBezeled = true
            f.bezelStyle = .roundedBezel
            f.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        }
        presets.alignment = .right
        blocked.placeholderString = "instagram.com, reddit.com"
        blocked.toolTip = "In every window, while Simple Timer is open"
        blocked.setAccessibilityLabel("Blocked sites")
        blocked.widthAnchor.constraint(equalToConstant: 270).isActive = true
        words.toolTip = "What you see instead of the site"
        words.setAccessibilityLabel("Reminder on blocked sites")
        words.usesSingleLineMode = false
        words.cell?.wraps = true
        words.cell?.isScrollable = false
        words.bezelStyle = .squareBezel
        words.widthAnchor.constraint(equalToConstant: 270).isActive = true
        words.heightAnchor.constraint(equalToConstant: 56).isActive = true
        when.target = self
        when.action = #selector(whenPicked)
        when.setAccessibilityLabel("When sites are blocked")
        presets.placeholderString = standardPresets.map(String.init).joined(separator: ", ")
        presets.toolTip = "Up to six, in minutes, with commas between"
        presets.setAccessibilityLabel("Quick times in minutes")
        presets.widthAnchor.constraint(equalToConstant: 178).isActive = true

        var rows: [NSView] = [row("Alarm", alarm)]
        rows.append(toggle("Sounds", { [app] in app.sounds.clicksOn }, { [app] in app.sounds.clicksOn = $0 }))
        rows.append(toggle("Keep me on task", { [app] in app.focus.on }, { [app] in app.setFocus($0) }))
        let take = toggle("Pip can move the mouse", { [app] in app.pipTakesPointer }, { [app] in app.pipTakesPointer = $0 }) as! NSStackView
        let show = NSButton(title: "Try it", target: self, action: #selector(tryIt))
        show.controlSize = .small
        take.insertArrangedSubview(show, at: 2)
        take.toolTip = "Only to bring you back. Touch the mouse or a key and Pip lets go"
        takeRow = take
        rows.append(take)
        places.target = self
        places.pullsDown = true
        places.setAccessibilityLabel("Not for work")
        places.menu!.delegate = self
        let allow = NSButton(title: "Allow…", target: self, action: #selector(allowWebsites))
        allow.controlSize = .small
        allow.toolTip = "Opens System Settings, where you can let Simple Timer see your browser"
        blockedRow = row("Your Mac is hiding websites from Pip", allow)
        placesRow = row("Not for work", places)
        wordsRow = row("Remind me", words, height: 56); whenRow = row("When", when)
        rows += [placesRow!, row("Blocked sites", blocked), blockedRow!, whenRow!, wordsRow!]
        rows.append(toggle("Open when I log in", { SMAppService.mainApp.status == .enabled }, { [app] on in
            do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
            catch { app.sounds.play(.reject) }
            if on, SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        }))
        let rest = [row("Size", size), row("Quick times", presets), row("Holidays", holiday),
                    toggle("Pip on the timer", { [app] in app.pipOnTimer }, { [app] in app.pipOnTimer = $0 }),
                    toggle("Show seconds", { [app] in !app.model.minutesOnly }, { [app] in app.model.minutesOnly = !$0 })]
        rows += rest
        restRows = rest
        let list = NSStackView(views: rows)
        list.orientation = .vertical
        list.spacing = 12

        let version = BubbleButton("Version \(News.version)", filled: false) { [app] in app.openNews() }
        version.toolTip = "What's new"
        let open = BubbleButton("More ▾", filled: false) { [weak self] in self?.app.sounds.play(.tap); self?.more = true; self?.tuck() }
        moreButton = open
        let all = NSStackView(views: [shelf, list, open, version])
        all.orientation = .vertical
        all.spacing = 26
        all.setCustomSpacing(14, after: list)
        all.setCustomSpacing(10, after: open)
        all.edgeInsets = NSEdgeInsets(top: 44, left: 30, bottom: 28, right: 30)
        list.widthAnchor.constraint(equalTo: shelf.widthAnchor).isActive = true
        all.widthAnchor.constraint(equalTo: shelf.widthAnchor, constant: 60).isActive = true
        for r in rows { r.widthAnchor.constraint(equalTo: list.widthAnchor).isActive = true }
        w.contentView = all
        w.setContentSize(all.fittingSize)
        w.initialFirstResponder = all
        return w
    }

    private func row(_ title: String, _ control: NSView, height: CGFloat = 24) -> NSView {
        let label = NSTextField(labelWithString: title)
        let r = NSStackView(views: [label, NSView(), control])
        r.heightAnchor.constraint(equalToConstant: height).isActive = true
        return r
    }

    private func toggle(_ title: String, _ get: @escaping () -> Bool, _ set: @escaping (Bool) -> Void) -> NSView {
        let s = NSSwitch()
        s.controlSize = .small
        s.target = self
        s.action = #selector(switched)
        s.setAccessibilityLabel(title)
        switches.append((s, get, set))
        return row(title, s)
    }

    // MARK: Changing things

    /// The places you said no to. Choosing one takes it off the list.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let list = app.focus.distractions.sorted { $0.value < $1.value }
        menu.addItem(NSMenuItem(title: list.isEmpty ? "Just the usual" : list.count == 1 ? list[0].value : "\(list.count) places", action: nil, keyEquivalent: ""))
        for (id, name) in list { menu.addItem(ActionItem("Allow \(name) again") { [weak self] in self?.app.focus.unmark(id); self?.app.sounds.play(.tap); self?.refresh() }) }
        if list.isEmpty { let none = NSMenuItem(title: "Pip asks about YouTube, Instagram and the like", action: nil, keyEquivalent: ""); none.isEnabled = false; menu.addItem(none) }
    }

    private var blockedRow: NSView?, placesRow: NSView?, takeRow: NSView?, whenRow: NSView?, wordsRow: NSView?, moreButton: NSView?, restRows: [NSView] = []
    @objc private func allowWebsites() {
        app.sounds.play(.tap)
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!)
    }
    /// Only what matters right now is on show. The window keeps its top where it was.
    private func tuck() {
        placesRow?.isHidden = !app.focus.on
        takeRow?.isHidden = !app.focus.on
        let blocks = !app.blocker.sites.isEmpty
        whenRow?.isHidden = !blocks; wordsRow?.isHidden = !blocks
        blockedRow?.isHidden = !((app.focus.on || blocks) && app.focus.blocked)
        restRows.forEach { $0.isHidden = !more }
        moreButton?.isHidden = more
        guard let window, let all = window.contentView else { return }
        let size = all.fittingSize, f = window.frame, height = window.frameRect(forContentRect: NSRect(origin: .zero, size: size)).height
        if abs(height - f.height) > 0.5 { window.setFrame(NSRect(x: f.minX, y: f.maxY - height, width: f.width, height: height), display: true) }
    }

    @objc private func switched(_ sender: NSSwitch) {
        switches.first { $0.0 === sender }?.set(sender.state == .on)
        app.sounds.play(.tap)
        refresh()
    }
    @objc private func alarmPicked() { app.setAlarm(alarm.selectedSegment < Alarm.allCases.count ? Alarm.allCases[alarm.selectedSegment] : nil) }
    @objc private func holidayPicked() { app.setHolidays(Holiday.Choice(rawValue: holiday.selectedSegment) ?? .calendar); refresh() }
    @objc private func sizePicked() {
        app.setSize(AppDelegate.sizes[size.selectedSegment].1)
        app.sounds.play(.tap)
    }
    @objc private func whenPicked() { app.blocker.always = when.selectedSegment == 0; app.sounds.play(.tap) }
    @objc private func tryIt() { app.tryCarrying() }

    /// Taking a site off asks once, with your own words, because that is the moment they are for.
    func block(_ typed: String, sure: ([String]) -> Bool) {
        let was = app.blocker.sites, new = Blocker.read(typed), gone = was.filter { !new.contains($0) }
        if !gone.isEmpty, !sure(gone) { app.blocker.set(was + new.filter { !was.contains($0) }) } else { app.blocker.set(new) }
        if app.blocker.sites.contains(where: { !was.contains($0) }) { app.focus.askPermission() }
    }
    private func sure(_ gone: [String]) -> Bool {
        let a = NSAlert()
        a.messageText = "Unblock \(gone.map { Focus.site($0).name }.joined(separator: ", "))?"
        a.informativeText = app.blocker.words
        a.addButton(withTitle: "Keep Blocked")
        a.addButton(withTitle: "Unblock")
        a.window.level = .modalPanel
        return a.runModal() == .alertSecondButtonReturn
    }
    func controlTextDidEndEditing(_ note: Notification) {
        let f = note.object as? NSTextField
        if f === words { app.blocker.words = words.stringValue; words.stringValue = app.blocker.words; return }
        if f === blocked {
            let typed = blocked.stringValue
            DispatchQueue.main.async { [weak self] in guard let self else { return }; block(typed, sure: sure); refresh() }
            return
        }
        app.setPresets(parsePresets(presets.stringValue))
        presets.stringValue = presetMinutes.map(String.init).joined(separator: ", ")
    }
}

/// A small working copy of the timer wearing one theme. Click it to use that theme.
final class ThemeTile: NSView {
    let theme: Theme
    var isChosen = false { didSet { needsDisplay = true; setAccessibilityValue(isChosen ? "chosen" : "") } }
    private let choose: () -> Void
    private let preview: TimerView
    private let label: NSTextField

    static let width: CGFloat = 108
    init(_ theme: Theme, yours: Bool = false, choose: @escaping () -> Void) {
        self.theme = theme
        self.choose = choose
        preview = TimerView(model: .sample(), theme: theme, frame: NSRect(x: 5, y: 25, width: 98, height: 42))
        label = NSTextField(labelWithString: theme.title + (yours ? " ✓" : ""))
        super.init(frame: .zero)
        label.font = .systemFont(ofSize: 11)
        label.alignment = .center
        label.frame = NSRect(x: 0, y: 0, width: 108, height: 16)
        addSubview(preview)
        addSubview(label)
        widthAnchor.constraint(equalToConstant: 108).isActive = true
        heightAnchor.constraint(equalToConstant: 72).isActive = true
        setAccessibilityElement(true)
        setAccessibilityRole(.radioButton)
        setAccessibilityLabel(theme.title + (yours ? ", yours" : ""))
    }
    required init?(coder: NSCoder) { fatalError() }

    static func grid(_ tiles: [ThemeTile]) -> NSGridView {
        let g = NSGridView(views: stride(from: 0, to: tiles.count, by: 4).map { Array(tiles[$0..<min($0 + 4, tiles.count)]) })
        g.columnSpacing = 4
        g.rowSpacing = 10
        return g
    }

    override func draw(_ dirtyRect: NSRect) {
        label.textColor = isChosen ? .labelColor : .secondaryLabelColor
        guard isChosen else { return }
        let ring = NSBezierPath(roundedRect: NSRect(x: 1.5, y: 21.5, width: 105, height: 49), xRadius: 14, yRadius: 14)
        ring.lineWidth = 2
        accent.setStroke()
        ring.stroke()
    }
    override func hitTest(_ point: NSPoint) -> NSView? { frame.contains(point) ? self : nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func mouseDown(with event: NSEvent) { choose() }
    override func accessibilityPerformPress() -> Bool { choose(); return true }
}

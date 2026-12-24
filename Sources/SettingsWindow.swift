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
    private var switches: [(NSSwitch, get: () -> Bool, set: (Bool) -> Void)] = []

    init(app: AppDelegate) { self.app = app }

    func show(takeFocus: Bool) {
        let w = window ?? build()
        refresh()
        w.present(takeFocus: takeFocus)
    }

    /// Shows what is true now, in case it was changed from a menu.
    func refresh() {
        guard window != nil else { return }
        tiles.forEach { $0.isChosen = $0.theme == app.view.theme }
        let now = app.panel.frame.size
        size.selectedSegment = AppDelegate.sizes.firstIndex { abs($0.1.width - now.width) < 2 && abs($0.1.height - now.height) < 2 } ?? -1
        alarm.selectedSegment = app.sounds.ringing.flatMap(Alarm.allCases.firstIndex) ?? Alarm.allCases.count
        holiday.selectedSegment = app.game.holidays.rawValue
        if presets.currentEditor() == nil { presets.stringValue = presetMinutes.map(String.init).joined(separator: ", ") }
        menuNeedsUpdate(places.menu!)
        for (control, get, _) in switches { control.state = get() ? .on : .off }
        tuck()
    }

    // MARK: Building

    private func build() -> QuietWindow {
        let w = QuietWindow()
        window = w
        w.onArrow = { [app] step in if let t = app.view.theme.neighbour(step) { app.setTheme(t) } }

        tiles = Theme.allCases.map { theme in ThemeTile(theme) { [weak self] in self?.app.setTheme(theme) } }
        let grid = ThemeTile.grid(tiles)

        holiday.target = self
        holiday.action = #selector(holidayPicked)
        holiday.toolTip = "Pip and the town dress up for the holidays"
        holiday.setAccessibilityLabel("Holidays")
        for c in [size, alarm, holiday] { c.selectedSegmentBezelColor = coral }
        size.target = self
        size.action = #selector(sizePicked)
        size.setAccessibilityLabel("Size")
        alarm.target = self
        alarm.action = #selector(alarmPicked)
        alarm.toolTip = "Click one to hear it"
        alarm.setAccessibilityLabel("Alarm sound")
        presets.delegate = self
        presets.alignment = .right
        presets.isBezeled = true
        presets.bezelStyle = .roundedBezel
        presets.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        presets.placeholderString = standardPresets.map(String.init).joined(separator: ", ")
        presets.toolTip = "Up to six, in minutes, with commas between"
        presets.setAccessibilityLabel("Quick times in minutes")
        presets.widthAnchor.constraint(equalToConstant: 178).isActive = true

        var rows: [NSView] = [row("Size", size), row("Alarm", alarm), row("Holidays", holiday), row("Quick times", presets)]
        rows.append(toggle("Pip on the timer", { [app] in app.pipOnTimer }, { [app] in app.pipOnTimer = $0 }))
        rows.append(toggle("Keep me on task", { [app] in app.focus.on }, { [app] in app.setFocus($0) }))
        places.target = self
        places.pullsDown = true
        places.setAccessibilityLabel("Not for work")
        places.menu!.delegate = self
        let allow = NSButton(title: "Allow…", target: self, action: #selector(allowWebsites))
        allow.controlSize = .small
        allow.toolTip = "Opens System Settings, where you can let Simple Timer see your browser"
        blockedRow = row("Your Mac is hiding websites from Pip", allow)
        placesRow = row("Not for work", places)
        rows += [blockedRow!, placesRow!]
        rows.append(toggle("Show seconds", { [app] in !app.model.minutesOnly }, { [app] in app.model.minutesOnly = !$0 }))
        rows.append(toggle("Click sounds", { [app] in app.sounds.clicksOn }, { [app] in app.sounds.clicksOn = $0 }))
        rows.append(toggle("Open when I log in", { SMAppService.mainApp.status == .enabled }, { [app] on in
            do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
            catch { app.sounds.play(.reject) }
            if on, SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        }))
        let list = NSStackView(views: rows)
        list.orientation = .vertical
        list.spacing = 12

        let version = BubbleButton("Version \(News.version)", filled: false) { [app] in app.openNews() }
        version.toolTip = "What's new"
        let all = NSStackView(views: [grid, list, version])
        all.orientation = .vertical
        all.spacing = 26
        all.setCustomSpacing(18, after: list)
        all.edgeInsets = NSEdgeInsets(top: 44, left: 30, bottom: 28, right: 30)
        list.widthAnchor.constraint(equalTo: grid.widthAnchor).isActive = true
        for r in rows { r.widthAnchor.constraint(equalTo: list.widthAnchor).isActive = true }
        w.contentView = all
        w.setContentSize(all.fittingSize)
        w.initialFirstResponder = all
        return w
    }

    private func row(_ title: String, _ control: NSView) -> NSView {
        let label = NSTextField(labelWithString: title)
        let r = NSStackView(views: [label, NSView(), control])
        r.heightAnchor.constraint(equalToConstant: 24).isActive = true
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

    private var blockedRow: NSView?, placesRow: NSView?
    @objc private func allowWebsites() {
        app.sounds.play(.tap)
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!)
    }
    /// Only what matters right now is on show. The window keeps its top where it was.
    private func tuck() {
        placesRow?.isHidden = !app.focus.on
        blockedRow?.isHidden = !(app.focus.on && app.focus.blocked)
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
    func controlTextDidEndEditing(_ note: Notification) {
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

    init(_ theme: Theme, choose: @escaping () -> Void) {
        self.theme = theme
        self.choose = choose
        preview = TimerView(model: .sample(), theme: theme, frame: NSRect(x: 5, y: 25, width: 98, height: 42))
        label = NSTextField(labelWithString: theme.title)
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
        setAccessibilityLabel(theme.title)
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
        coral.setStroke()
        ring.stroke()
    }
    override func hitTest(_ point: NSPoint) -> NSView? { frame.contains(point) ? self : nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func mouseDown(with event: NSEvent) { choose() }
    override func accessibilityPerformPress() -> Bool { choose(); return true }
}

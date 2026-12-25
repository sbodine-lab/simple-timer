import AppKit
import ServiceManagement

/// The one settings window: pick a look, a few habits, and the rest under More. Everything applies at once.
/// It only shows what you have. What is still to come is not hinted at.
final class SettingsWindow: NSObject, NSTextFieldDelegate, NSMenuDelegate {
    private unowned let app: AppDelegate
    private(set) var window: QuietWindow?
    private(set) var tiles: [ThemeTile] = []
    private let size = NSSegmentedControl(labels: AppDelegate.sizes.map(\.0), trackingMode: .selectOne, target: nil, action: nil)
    private let alarm = NSSegmentedControl(labels: Alarm.allCases.map(\.title) + ["None"], trackingMode: .selectOne, target: nil, action: nil)
    private let when = NSSegmentedControl(labels: ["Always", "During sessions"], trackingMode: .selectOne, target: nil, action: nil)
    private let name = WellField(150), presets = WellField(178), blocked = WellField(270), words = WellField(270, lines: 3)
    private let world = NSPopUpButton(), places = NSPopUpButton()
    private let shelf = NSStackView()
    private var stocked = "", front: [Theme] = []
    /// The rest, for once in a while, and every theme you kept.
    private var more = false, everyTheme = false
    private var switches: [(NSSwitch, get: () -> Bool, set: (Bool) -> Void)] = []
    private var cards: [Card] = []
    private let scroll = NSScrollView(), page = Page(), edges = [NSBox(), NSBox()]

    /// What the World row can be set to: only what has been seen, so it gives nothing away.
    private var worlds: [(title: String, on: Bool, pick: () -> Void)] {
        let app = app
        return app.game.worldChoices.map { c in (c.title, c == app.game.worldChoice, { app.setWorld(c) }) }
    }

    init(app: AppDelegate) { self.app = app }

    func show(takeFocus: Bool) {
        if window?.isVisible != true { more = false; everyTheme = false; front = []; stocked = "" }
        let w = window ?? build()
        refresh()
        if !w.isVisible { page.scroll(.zero) }
        w.present(takeFocus: takeFocus)
    }

    /// Shows what is true now, in case it was changed from a menu.
    func refresh() {
        guard window != nil else { return }
        stock()
        tiles.forEach { $0.isChosen = $0.theme == app.view.theme }
        let now = app.panel.frame.size
        for c in [size, alarm, when] { c.selectedSegmentBezelColor = accent }
        size.selectedSegment = AppDelegate.sizes.firstIndex { abs($0.1.width - now.width) < 2 && abs($0.1.height - now.height) < 2 } ?? -1
        alarm.selectedSegment = app.sounds.alarm.flatMap(Alarm.allCases.firstIndex) ?? Alarm.allCases.count
        name.show(app.defaults.string(forKey: "you.name") ?? "")
        presets.show(presetMinutes.map(String.init).joined(separator: ", "))
        blocked.show(app.blocker.sites.joined(separator: ", "))
        words.show(app.blocker.words)
        when.selectedSegment = app.blocker.always ? 0 : 1
        menuNeedsUpdate(world.menu!); menuNeedsUpdate(places.menu!)
        for (control, get, _) in switches { control.state = get() ? .on : .off }
        tuck()
    }

    // MARK: Themes

    /// Fills the shelf: the ones always there, this week's two with a word about them, and the ones you have kept.
    private func stock() {
        let t = app.themes, kept = app.weekly.kept, on = app.view.theme
        // One row of yours, with the one that is on among them. It stays as it is while you pick.
        if front.isEmpty || !front.allSatisfy(t.mine.contains) || t.mine.contains(on) && !front.contains(on) || front.count < min(6, t.mine.count) {
            front = Array(t.mine.prefix(6))
            if t.mine.contains(on), !front.contains(on) { front[5] = on }
        }
        let mine = everyTheme ? t.mine : front, now = "\(t.week) \(mine) \(kept) \(t.mine.count)"
        guard now != stocked else { return }
        stocked = now
        func tile(_ theme: Theme) -> ThemeTile { ThemeTile(theme, yours: t.week.contains(theme) && kept.contains(theme)) { [weak self] in self?.app.setTheme(theme) } }
        let always = t.always.map(tile), week = t.week.map(tile), set = Weekly.now(app.game.now()).name, have = t.week.filter(kept.contains).count
        let name = NSTextField(labelWithString: set), about = NSTextField(wrappingLabelWithString: "Here through Sunday. " + (have == 0 ? "Finish a session with one and it's yours." : have == 1 ? "One is yours. A session keeps the other." : "Both are yours."))
        name.font = roundedFont(15, .semibold)
        about.font = .systemFont(ofSize: 12); about.textColor = .secondaryLabelColor; about.isSelectable = false
        about.preferredMaxLayoutWidth = 200
        let words = NSStackView(views: [name, about])
        words.orientation = .vertical; words.alignment = .leading; words.spacing = 3
        let row = NSStackView(views: [ThemeTile.grid(week, says: set + ", here this week"), words])
        row.spacing = 16; row.alignment = .top
        words.topAnchor.constraint(equalTo: row.topAnchor, constant: 4).isActive = true
        words.widthAnchor.constraint(equalToConstant: ThemeTile.width * 2 + 8 - row.spacing).isActive = true // so the two tiles sit in the first two columns
        var all: [NSView] = [ThemeTile.grid(always, says: "Themes"), row], yours: [ThemeTile] = []
        if !mine.isEmpty {
            yours = mine.map { theme in ThemeTile(theme, small: true) { [weak self] in self?.app.setTheme(theme) } }
            let title = NSTextField(labelWithString: "Yours"), head = NSStackView(views: [title, NSView()])
            title.font = roundedFont(12, .semibold); title.textColor = .secondaryLabelColor
            head.edgeInsets.left = 5
            if t.mine.count > 6 {
                head.addArrangedSubview(BubbleButton(everyTheme ? "Show fewer" : "Show all", filled: false) { [weak self] in
                    guard let self else { return }
                    app.sounds.play(.tap); everyTheme.toggle(); refresh()
                })
            }
            head.heightAnchor.constraint(equalToConstant: 24).isActive = true
            let own = NSStackView(views: [head, ThemeTile.grid(yours, says: "Yours")])
            own.orientation = .vertical; own.alignment = .leading; own.spacing = 2
            head.widthAnchor.constraint(equalToConstant: ThemeTile.width * 4 + 12).isActive = true
            all.append(own)
        }
        shelf.arrangedSubviews.forEach { $0.removeFromSuperview() }
        all.forEach(shelf.addArrangedSubview)
        if all.count > 2 { shelf.setCustomSpacing(6, after: row) }
        tiles = always + week + yours
    }

    /// The arrow keys go from tile to tile, and up and down to the closest one in the next row.
    private func move(_ step: Int) {
        guard let i = tiles.firstIndex(where: \.isChosen) else { return }
        let from = tiles[i], held = window?.firstResponder === from
        var to: ThemeTile?
        if abs(step) == 1 { to = tiles.indices.contains(i + step) ? tiles[i + step] : nil } else {
            shelf.layoutSubtreeIfNeeded()
            func middle(_ t: ThemeTile) -> CGPoint { let r = t.convert(t.bounds, to: page); return CGPoint(x: r.midX, y: r.midY) }
            let a = middle(from), down: CGFloat = step > 0 ? 1 : -1
            to = tiles.filter { (middle($0).y - a.y) * down > 10 }.min { let p = middle($0), q = middle($1); return (abs(p.y - a.y).rounded(), abs(p.x - a.x)) < (abs(q.y - a.y).rounded(), abs(q.x - a.x)) }
        }
        guard let theme = to?.theme else { return }
        app.setTheme(theme)
        guard let now = tiles.first(where: { $0.theme == theme }) else { return }
        if held { window?.makeFirstResponder(now) }
        now.scrollToVisible(now.bounds.insetBy(dx: 0, dy: -12))
    }

    // MARK: Building

    private func build() -> QuietWindow {
        let w = QuietWindow()
        window = w
        w.onArrow = { [weak self] in self?.move($0) }
        // What was typed counts, also when the window is closed right after.
        w.onClosed = { [weak w] in w?.makeFirstResponder(nil) }

        shelf.orientation = .vertical
        shelf.alignment = .leading
        shelf.spacing = 14
        shelf.widthAnchor.constraint(equalToConstant: ThemeTile.width * 4 + 12).isActive = true

        for (c, action, says) in [(size, #selector(sizePicked), "Size"), (alarm, #selector(alarmPicked), "Alarm sound"), (when, #selector(whenPicked), "When sites are blocked")] {
            c.target = self; c.action = action
            c.setAccessibilityLabel(says)
        }
        alarm.toolTip = "Choose a sound to hear a preview"
        for (f, says, tip, example) in [(name, "What Pip calls you", "For Pip's morning greeting. A name is optional.", "Your name"), (presets, "Quick times in minutes", "Enter up to six times in minutes, separated by commas", standardPresets.map(String.init).joined(separator: ", ")),
                                        (blocked, "Blocked sites", "In every window, while Pip the Timer is open", "instagram.com, reddit.com"), (words, "Reminder on blocked sites", "Write the message you want to see when a site is blocked", "")] {
            f.field.delegate = self
            f.field.setAccessibilityLabel(says)
            f.field.toolTip = tip
            f.field.placeholderString = example
        }
        world.setAccessibilityLabel("World"); world.toolTip = "What your town looks like"
        places.pullsDown = true
        places.setAccessibilityLabel("Places Pip asks about")
        for p in [world, places] { p.menu!.delegate = self }

        let take = toggle("Let Pip move the pointer", { [app] in app.pipTakesPointer }, { [app] in app.pipTakesPointer = $0 })
        let show = NSButton(title: "Try it", target: self, action: #selector(tryIt))
        show.controlSize = .small
        take.insertArrangedSubview(show, at: 2)
        take.toolTip = "Pip brings your pointer back to work. Move it or press a key to take over."
        takeRow = take
        let allow = NSButton(title: "Allow…", target: self, action: #selector(allowWebsites))
        allow.controlSize = .small
        allow.toolTip = "Open System Settings to let Pip read tab addresses"
        blockedRow = row("Pip needs access to tab addresses", allow)
        placesRow = row("Pip asks about", places)
        wordsRow = row("Remind me", words, height: 70); whenRow = row("When", when)

        // What belongs together lies together: you and your town, what you hear, and staying on task.
        cards = [
            Card([row("Pip calls you", name), row("World", world), row("Headlines on breaks", TopicsButton(app))]),
            Card([row("Alarm", alarm), toggle("Sounds", { [app] in app.sounds.clicksOn }, { [app] in app.sounds.clicksOn = $0 })]),
            Card([toggle("Keep me on task", { [app] in app.focus.on }, { [app] in app.setFocus($0) }), placesRow!, takeRow!, blockedRow!, row("Blocked sites", blocked), whenRow!, wordsRow!]),
            // Behind More: the timer itself, then the Mac.
            Card([row("Size", size), row("Quick times", presets), toggle("Pip on the timer", { [app] in app.pipOnTimer }, { [app] in app.pipOnTimer = $0 }),
                  toggle("Show seconds", { [app] in !app.model.minutesOnly }, { [app] in app.model.minutesOnly = !$0 })]),
            Card([toggle("Open when I log in", { SMAppService.mainApp.status == .enabled }, { [app] on in
                do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
                catch { app.sounds.play(.reject) }
                if on, SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
            })]),
            Card(([("New time", "⌃⌥T"), ("Pause or resume", "⌃⌥P"), ("Show or hide the timer", "⌃⌥H"), ("Hold a thought", "⌃⌥N"), ("Resize the timer", "⌃⌥=  ⌃⌥-")]).map { what, keys in
                let k = NSTextField(labelWithString: keys)
                k.font = .systemFont(ofSize: 13); k.textColor = .secondaryLabelColor
                k.setAccessibilityLabel(keys.replacingOccurrences(of: "⌃⌥", with: "Control Option "))
                return row(what, k, height: 28)
            }),
        ]

        let version = BubbleButton("Version \(News.version)", filled: false) { [app] in app.openNews() }
        version.toolTip = "What's new"
        let open = BubbleButton("More ▾", filled: false) { [weak self] in self?.unfold(true) }, shut = BubbleButton("Less ▴", filled: false) { [weak self] in self?.unfold(false) }
        moreButtons = [open, shut]
        let foot = NSStackView(views: [open, shut, version])
        foot.spacing = 10
        let all = NSStackView(views: [shelf] + cards + [foot])
        all.orientation = .vertical
        all.spacing = 12
        all.setCustomSpacing(18, after: shelf)
        all.edgeInsets = NSEdgeInsets(top: 14, left: 30, bottom: 16, right: 30)
        for c in cards { c.widthAnchor.constraint(equalTo: shelf.widthAnchor).isActive = true }
        all.translatesAutoresizingMaskIntoConstraints = false; page.translatesAutoresizingMaskIntoConstraints = false
        page.addSubview(all)

        // Lower screens scroll. The words then go under a thin line, not under the close button.
        let root = NSView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true; scroll.autohidesScrollers = true; scroll.scrollerStyle = .overlay
        scroll.documentView = page
        scroll.automaticallyAdjustsContentInsets = false
        for v in [scroll] + edges { v.translatesAutoresizingMaskIntoConstraints = false; root.addSubview(v) }
        for e in edges { e.boxType = .separator }
        NSLayoutConstraint.activate([
            all.topAnchor.constraint(equalTo: page.topAnchor), all.bottomAnchor.constraint(equalTo: page.bottomAnchor), all.leadingAnchor.constraint(equalTo: page.leadingAnchor), all.trailingAnchor.constraint(equalTo: page.trailingAnchor),
            all.widthAnchor.constraint(equalTo: shelf.widthAnchor, constant: 60),
            page.topAnchor.constraint(equalTo: scroll.contentView.topAnchor), page.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            scroll.topAnchor.constraint(equalTo: root.topAnchor, constant: Self.bar), scroll.bottomAnchor.constraint(equalTo: root.bottomAnchor), scroll.leadingAnchor.constraint(equalTo: root.leadingAnchor), scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            edges[0].topAnchor.constraint(equalTo: scroll.topAnchor), edges[1].bottomAnchor.constraint(equalTo: root.bottomAnchor),
        ] + edges.flatMap { [$0.leadingAnchor.constraint(equalTo: root.leadingAnchor), $0.trailingAnchor.constraint(equalTo: root.trailingAnchor)] })
        scroll.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(scrolled), name: NSView.boundsDidChangeNotification, object: scroll.contentView)
        w.contentView = root
        w.setContentSize(NSSize(width: page.fittingSize.width, height: 600))
        w.initialFirstResponder = root
        return w
    }
    private static let bar: CGFloat = 28, tallest: CGFloat = 756

    private func row(_ title: String, _ control: NSView, height: CGFloat = 34) -> NSStackView {
        let label = NSTextField(labelWithString: title)
        let r = NSStackView(views: [label, NSView(), control])
        r.edgeInsets = NSEdgeInsets(top: 0, left: 14, bottom: 0, right: 12)
        r.heightAnchor.constraint(equalToConstant: height).isActive = true
        return r
    }

    private func toggle(_ title: String, _ get: @escaping () -> Bool, _ set: @escaping (Bool) -> Void) -> NSStackView {
        let s = NSSwitch()
        s.controlSize = .small
        s.target = self
        s.action = #selector(switched)
        s.setAccessibilityLabel(title)
        switches.append((s, get, set))
        return row(title, s)
    }

    // MARK: Changing things

    private func fillWorlds(_ menu: NSMenu) {
        let all = worlds
        for (i, w) in all.enumerated() {
            if i == 1 || i == all.count - 2, i > 0, menu.items.last?.isSeparatorItem == false { menu.addItem(.separator()) }
            menu.addItem(ActionItem(w.title, on: w.on) { [weak self] in w.pick(); self?.refresh() })
            if w.on { world.select(menu.items.last) }
        }
    }
    /// Where Pip asks "for this?": the usual places in groups, any you added, and the ones you said are not for work.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if menu === world.menu { return fillWorlds(menu) }
        let f = app.focus, groups = Focus.groups
        func ids(_ g: Focus.Group) -> [(String, String)] { g.sites.map { ("site:" + $0, Focus.site($0).name) } + g.apps.sorted { $0.value < $1.value }.map { ($0.key, $0.value) } }
        let on = groups.filter { g in ids(g).contains { Focus.often($0.0) } }.map(\.name)
        menu.addItem(NSMenuItem(title: on.count == groups.count ? "All default groups" : on.isEmpty ? "Only what you add" : on.count <= 2 ? on.joined(separator: " and ") : "\(on.count) kinds of places", action: nil, keyEquivalent: ""))
        for g in groups {
            let list = ids(g), some = list.filter { Focus.often($0.0) }.count
            let item = NSMenuItem(title: g.name, action: nil, keyEquivalent: ""), sub = NSMenu()
            item.state = some == list.count ? .on : some == 0 ? .off : .mixed
            sub.addItem(ActionItem("All of \(g.name)", on: some == list.count) { [weak self] in
                for (id, _) in list { f.set(id, asks: some < list.count) }
                self?.app.sounds.play(.tap)
            })
            sub.addItem(.separator())
            var seen = Set<String>()
            for (id, name) in list where seen.insert(name).inserted || !id.hasPrefix("site:") {
                let twins = list.filter { $0.1 == name }.map(\.0) // X is two addresses
                sub.addItem(ActionItem(name, on: Focus.often(id)) { [weak self] in let now = !Focus.often(id); twins.forEach { f.set($0, asks: now) }; self?.app.sounds.play(.tap) })
            }
            item.submenu = sub
            menu.addItem(item)
        }
        menu.addItem(.separator())
        for id in Focus.added.sorted() {
            menu.addItem(ActionItem(Focus.site(String(id.dropFirst(5))).name, on: true) { [weak self] in f.set(id, asks: false); self?.app.sounds.play(.tap) })
        }
        menu.addItem(ActionItem("Add a Site…") { [weak self] in self?.addSite() })
        let mine = f.distractions.sorted { $0.value < $1.value }
        if !mine.isEmpty {
            menu.addItem(.separator())
            let head = NSMenuItem(title: "Not for work", action: nil, keyEquivalent: ""); head.isEnabled = false; menu.addItem(head)
            for (id, name) in mine { menu.addItem(ActionItem("Allow \(name) Again") { [weak self] in f.unmark(id); self?.app.sounds.play(.tap); self?.refresh() }) }
        }
    }
    private func addSite() {
        let a = NSAlert(), field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        a.messageText = "Add a site"
        a.informativeText = "During a timer, Pip will ask if you need this site for work."
        field.placeholderString = "example.com"
        a.accessoryView = field
        a.addButton(withTitle: "Add"); a.addButton(withTitle: "Cancel")
        a.window.initialFirstResponder = field
        guard let window else { return }
        a.beginSheetModal(for: window) { [weak self] r in
            guard r == .alertFirstButtonReturn, let self, let host = Focus.cleanSite(field.stringValue) else { return }
            app.focus.set("site:" + host, asks: true)
            app.sounds.play(.tap)
        }
    }

    private var blockedRow: NSView?, placesRow: NSView?, takeRow: NSView?, whenRow: NSView?, wordsRow: NSView?, moreButtons: [NSView] = []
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
        cards.dropFirst(3).forEach { $0.isHidden = !more }
        moreButtons[0].isHidden = more; moreButtons[1].isHidden = !more
        cards.forEach { $0.needsDisplay = true }
        guard let window else { return }
        page.layoutSubtreeIfNeeded()
        let area = (window.isVisible ? window.screen : NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? .main)?.visibleFrame, f = window.frame
        let whole = page.fittingSize.height + Self.bar, height = min(whole, Self.tallest, (area?.height ?? 900) - 20)
        scroll.verticalScrollElasticity = whole > height + 0.5 ? .automatic : .none
        if abs(height - f.height) > 0.5 {
            var y = f.maxY - height
            if window.isVisible, let area { y = max(y, min(area.minY + 10, f.minY)) } // it grows down, and up once there is no more space
            window.setFrame(NSRect(x: f.minX, y: y, width: f.width, height: height), display: true)
        }
        scrolled()
    }
    /// A line where the page goes on.
    @objc private func scrolled() {
        let seen = scroll.contentView.bounds
        edges[0].isHidden = seen.minY < 1
        edges[1].isHidden = seen.maxY > page.frame.height - 1
    }
    /// More, and less again. What has come up slides into view.
    private func unfold(_ on: Bool) {
        app.sounds.play(.tap)
        more = on
        tuck()
        guard on, let window else { return }
        window.layoutIfNeeded()
        let clip = scroll.contentView, end = min(page.frame.height - clip.bounds.height, cards[3].frame.minY - 60)
        guard end > clip.bounds.minY else { return }
        NSAnimationContext.runAnimationGroup { c in
            c.duration = Feel.on ? 0.3 : 0
            c.timingFunction = CAMediaTimingFunction(name: .easeOut)
            clip.animator().setBoundsOrigin(NSPoint(x: 0, y: end))
        }
        scroll.reflectScrolledClipView(clip)
    }

    @objc private func switched(_ sender: NSSwitch) {
        switches.first { $0.0 === sender }?.set(sender.state == .on)
        app.sounds.play(.tap)
        refresh()
    }
    @objc private func alarmPicked() { app.setAlarm(alarm.selectedSegment < Alarm.allCases.count ? Alarm.allCases[alarm.selectedSegment] : nil) }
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
        // Return is done with it, so the arrow keys pick themes again.
        if note.userInfo?["NSTextMovement"] as? Int == NSTextMovement.return.rawValue { DispatchQueue.main.async { [weak self] in if f?.currentEditor() != nil { self?.window?.makeFirstResponder(nil) } } }
        if f === name.field {
            let typed = String(name.field.stringValue.split(whereSeparator: \.isWhitespace).joined(separator: " ").prefix(24)).trimmingCharacters(in: .whitespaces)
            name.field.stringValue = typed
            guard typed != app.defaults.string(forKey: "you.name") ?? "" else { return }
            app.defaults.set(typed, forKey: "you.name")
            app.today.refresh()
        } else if f === words.field {
            app.blocker.words = words.field.stringValue
            words.field.stringValue = app.blocker.words
        } else if f === blocked.field {
            let typed = blocked.field.stringValue
            DispatchQueue.main.async { [weak self] in guard let self else { return }; block(typed, sure: sure); refresh() }
        } else {
            app.setPresets(parsePresets(presets.field.stringValue))
            presets.field.stringValue = presetMinutes.map(String.init).joined(separator: ", ")
        }
    }
}

/// The page inside, from the top down.
private final class Page: NSView { override var isFlipped: Bool { true } }

/// Rows that belong together, on a soft card with a thin line between them.
final class Card: NSView {
    private let rows: [NSView]
    init(_ rows: [NSView]) {
        self.rows = rows
        super.init(frame: .zero)
        let s = NSStackView(views: rows)
        s.orientation = .vertical; s.spacing = 0
        s.translatesAutoresizingMaskIntoConstraints = false
        addSubview(s)
        NSLayoutConstraint.activate([s.topAnchor.constraint(equalTo: topAnchor, constant: 2), s.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2), s.leadingAnchor.constraint(equalTo: leadingAnchor), s.trailingAnchor.constraint(equalTo: trailingAnchor)]
            + rows.map { $0.widthAnchor.constraint(equalTo: s.widthAnchor) })
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layout() { super.layout(); needsDisplay = true }
    override func draw(_ dirtyRect: NSRect) {
        let dark = Touch.dark(effectiveAppearance), ink = NSColor(white: dark ? 1 : 0, alpha: 1), shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 12, yRadius: 12)
        ink.withAlphaComponent(dark ? 0.055 : 0.03).setFill(); shape.fill()
        if Touch.firm { ink.withAlphaComponent(0.6).setStroke(); shape.stroke() }
        ink.withAlphaComponent(Touch.firm ? 0.5 : dark ? 0.09 : 0.07).setFill()
        for r in rows.filter({ !$0.isHidden }).dropFirst() { NSRect(x: 14, y: r.convert(r.bounds, to: self).maxY.rounded(), width: bounds.width - 14, height: 0.5).fill() }
    }
}

/// Somewhere to type, pressed into the page, with a ring in the accent while you do.
final class WellField: NSView {
    private final class Field: NSTextField {
        var onFocus: (Bool) -> Void = { _ in }
        override func becomeFirstResponder() -> Bool { let ok = super.becomeFirstResponder(); if ok { onFocus(true) }; return ok }
        override func textDidEndEditing(_ note: Notification) { super.textDidEndEditing(note); onFocus(currentEditor() != nil) }
    }
    let field: NSTextField = Field()
    private var typing = false { didSet { needsDisplay = true } }

    /// What it is filled with where there is no page under it, like on the sky.
    var fill: NSColor?

    init(_ width: CGFloat, lines: Int = 1, high: CGFloat = 24, font: NSFont = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)) {
        super.init(frame: .zero)
        field.isBordered = false; field.drawsBackground = false; field.focusRingType = .none
        field.font = font
        field.cell?.isScrollable = lines == 1; field.cell?.wraps = lines > 1
        field.usesSingleLineMode = lines == 1
        field.translatesAutoresizingMaskIntoConstraints = false
        (field as! Field).onFocus = { [weak self] in self?.typing = $0 }
        addSubview(field)
        let high = lines == 1 ? high : CGFloat(lines) * 16 + 10
        setFrameSize(NSSize(width: width, height: high))
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: width), heightAnchor.constraint(equalToConstant: high),
            field.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 7), field.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -7),
        ] + (lines == 1 ? [field.centerYAnchor.constraint(equalTo: centerYAnchor)] : [field.topAnchor.constraint(equalTo: topAnchor, constant: 5), field.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -5)]))
    }
    required init?(coder: NSCoder) { fatalError() }
    /// Not while you are typing in it.
    func show(_ s: String) { if field.currentEditor() == nil { field.stringValue = s } }
    override func mouseDown(with event: NSEvent) { window?.makeFirstResponder(field) }
    override var mouseDownCanMoveWindow: Bool { false }
    override func draw(_ dirtyRect: NSRect) {
        Touch.well(bounds, radius: 8, dark: Touch.dark(effectiveAppearance), fill: fill)
        guard typing else { return }
        let ring = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 7, yRadius: 7)
        ring.lineWidth = 2; accent.setStroke(); ring.stroke()
    }
}

/// A small working copy of the timer wearing one theme. Click it to use that theme.
final class ThemeTile: NSView {
    let theme: Theme
    var isChosen = false { didSet { needsDisplay = true; setAccessibilityValue(isChosen ? 1 : 0) } }
    private let choose: () -> Void
    private let label: NSTextField, small: Bool, ring: NSRect

    static let width: CGFloat = 108
    init(_ theme: Theme, yours: Bool = false, small: Bool = false, choose: @escaping () -> Void) {
        self.theme = theme
        self.choose = choose
        self.small = small
        let wide = small ? 70.5 : Self.width, high: CGFloat = small ? 52 : 72, view = small ? NSRect(x: 4, y: 19, width: wide - 8, height: 29) : NSRect(x: 5, y: 25, width: 98, height: 42)
        ring = view.insetBy(dx: small ? -3 : -3.5, dy: small ? -3 : -3.5)
        label = NSTextField(labelWithString: theme.title + (yours ? " ✓" : ""))
        super.init(frame: .zero)
        label.font = .systemFont(ofSize: small ? 10 : 11)
        label.alignment = .center
        label.frame = NSRect(x: 0, y: 0, width: wide, height: small ? 14 : 16)
        addSubview(TimerView(model: .sample(), theme: theme, frame: view))
        addSubview(label)
        widthAnchor.constraint(equalToConstant: wide).isActive = true
        heightAnchor.constraint(equalToConstant: high).isActive = true
        setAccessibilityElement(true)
        setAccessibilityRole(.radioButton)
        setAccessibilityLabel(theme.title + (yours ? ", yours" : ""))
        setAccessibilityValue(0)
    }
    required init?(coder: NSCoder) { fatalError() }

    static func grid(_ tiles: [ThemeTile], says what: String) -> NSGridView {
        let across = tiles.first?.small == true ? 6 : 4
        let g = NSGridView(views: stride(from: 0, to: tiles.count, by: across).map { Array(tiles[$0..<min($0 + across, tiles.count)]) })
        g.columnSpacing = 4
        g.rowSpacing = across == 6 ? 6 : 10
        g.setContentHuggingPriority(.required, for: .horizontal) // a short row stays together
        g.setAccessibilityElement(true); g.setAccessibilityRole(.radioGroup); g.setAccessibilityLabel(what)
        return g
    }

    override func draw(_ dirtyRect: NSRect) {
        label.textColor = isChosen ? .labelColor : .secondaryLabelColor
        guard isChosen else { return }
        let round: CGFloat = small ? 10 : 14, line = NSBezierPath(roundedRect: ring, xRadius: round, yRadius: round)
        line.lineWidth = 2
        accent.setStroke()
        line.stroke()
    }
    override func hitTest(_ point: NSPoint) -> NSView? { frame.contains(point) ? self : nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func mouseDown(with event: NSEvent) { choose() }
    // Tab comes to the one that is on, and the arrow keys go on from there.
    override var acceptsFirstResponder: Bool { isChosen && NSApp.isFullKeyboardAccessEnabled }
    override func keyDown(with event: NSEvent) { if [123, 124, 125, 126].contains(event.keyCode), let window { window.keyDown(with: event) } else { super.keyDown(with: event) } }
    override var focusRingMaskBounds: NSRect { bounds }
    override func drawFocusRingMask() { NSBezierPath(roundedRect: ring.insetBy(dx: -1, dy: -1), xRadius: small ? 11 : 15, yRadius: small ? 11 : 15).fill() }
    // It is one thing to pick, not the words inside it.
    override func accessibilityChildren() -> [Any]? { [] }
    override func accessibilityPerformPress() -> Bool { choose(); return true }
}

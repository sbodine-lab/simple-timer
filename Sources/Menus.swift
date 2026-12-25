import AppKit

/// A menu item that runs a closure.
final class ActionItem: NSMenuItem {
    private let run: () -> Void
    init(_ title: String, key: String = "", modifiers: NSEvent.ModifierFlags = .command, on: Bool = false,
         _ run: @escaping () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(fire), keyEquivalent: key)
        target = self
        keyEquivalentModifierMask = modifiers
        state = on ? .on : .off
    }
    required init(coder: NSCoder) { fatalError() }
    @objc private func fire() { run() }
}

extension AppDelegate {
    static let sizes: [(String, NSSize)] = [
        ("Small", NSSize(width: 150, height: 56)), ("Medium", NSSize(width: 230, height: 96)),
        ("Large", NSSize(width: 340, height: 140)),
    ]
    private var global: NSEvent.ModifierFlags { [.control, .option] }

    func buildMainMenu() {
        let main = NSMenu()
        let hideOthers = NSMenuItem(title: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        func add(_ title: String, _ items: [NSMenuItem]) { main.addItem(submenu(title, items)) }
        add("Pip the Timer", [
            ActionItem("About Pip the Timer") { [weak self] in self?.openAbout() },
            .separator(),
            ActionItem("Settings…", key: ",") { [weak self] in self?.openSettings() },
            ActionItem("Restore a Backup…") { [weak self] in self?.openBackups() },
            .separator(),
            NSMenuItem(title: "Hide Pip the Timer", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h"),
            hideOthers,
            NSMenuItem(title: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: ""),
            .separator(),
            NSMenuItem(title: "Quit Pip the Timer", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"),
        ])
        add("Timer", [
            ActionItem("New Time…", key: "n") { [weak self] in self?.focusInput() },
            ActionItem("Today", key: "d") { [weak self] in self?.openToday() },
            .separator(),
            NSMenuItem(title: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"),
        ])
        add("Edit", [
            ActionItem("Undo", key: "z") { [weak self] in
                // Typing first, then the last thing taken away.
                if let t = NSApp.keyWindow?.firstResponder as? NSTextView, t.undoManager?.canUndo == true { t.undoManager?.undo() } else { self?.today.putBack() }
            },
            ActionItem("Redo", key: "z", modifiers: [.command, .shift]) {
                if let t = NSApp.keyWindow?.firstResponder as? NSTextView { t.undoManager?.redo() }
            },
            .separator(),
            NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"),
            NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"),
            NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"),
            NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"),
        ])
        add("Theme", [])
        themeMenu = main.items.last?.submenu
        themeMenu?.delegate = self
        add("Window", [NSMenuItem(title: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m"),
                       ActionItem("Show or Hide Timer") { [weak self] in self?.toggleVisible() }])
        NSApp.windowsMenu = main.items.last?.submenu
        add("Help", [ActionItem("What's New") { [weak self] in self?.openNews() },
                     ActionItem("Welcome Tour") { [weak self] in self?.welcome.show(takeFocus: true, again: true) }])
        NSApp.helpMenu = main.items.last?.submenu
        NSApp.mainMenu = main
    }

    private func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let menu = NSMenu(title: title)
        items.forEach(menu.addItem)
        item.submenu = menu
        return item
    }

    private func label(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    private var endTime: String {
        Date(timeIntervalSinceNow: model.remaining).formatted(date: .omitted, time: .shortened)
    }

    /// The newest on top. Each has its own two things to do.
    private var thoughtItems: [NSMenuItem] {
        thoughts.all.reversed().map { t in
            let item = submenu(t.text.count > 46 ? t.text.prefix(45) + "…" : t.text, [
                ActionItem("Copy") { [weak self] in self?.tray.copy(t.text); self?.sounds.play(.tap) },
                ActionItem("Clear") { [weak self] in self?.clear(t) },
            ])
            item.toolTip = t.text
            return item
        } + (thoughts.all.count > 1 ? [.separator(), ActionItem("Clear All") { [weak self] in self?.clear(nil) }] : [])
    }
    private func clear(_ t: Thoughts.Thought?) {
        if let t { thoughts.clear(t) } else { thoughts.clearAll() }
        if tray.panel != nil { tray.show(tray.shown.filter { s in t.map { $0.at != s.at || $0.text != s.text } ?? false }) }
        sounds.play(.tap)
    }

    /// The same three groups as in Settings. Many of your own go in a menu of their own, so it still fits on the screen.
    private var themeItems: [NSMenuItem] {
        func items(_ some: [Theme]) -> [NSMenuItem] { some.map { t in ActionItem(t.title, on: view.theme == t) { [weak self] in self?.setTheme(t) } } }
        let t = themes, mine = items(t.mine), many = submenu("Yours", mine)
        many.state = t.mine.contains(view.theme) ? .on : .off
        return items(t.always) + [.sectionHeader(title: Weekly.now(game.now()).name)] + items(t.week) + (mine.isEmpty ? [] : mine.count > 6 ? [.separator(), many] : [.sectionHeader(title: "Yours")] + mine)
    }

    /// The menu bar menu and the right-click menu are the same one, built when opened.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if menu === themeMenu { themeItems.forEach(menu.addItem); return }

        var items: [NSMenuItem] = []
        if model.finished {
            items += [label(model.calm ? "\(spoken(max(1, (model.worked / 60).rounded()) * 60)) counted" : "Time's up"),
                      ActionItem(model.calm ? "Done" : "Stop Alarm", key: "p", modifiers: global) { [weak self] in self?.stopAlarm() }]
        } else if model.open {
            items.append(label((model.over ? "\(spoken(max(1, (model.worked / 60).rounded(.down)) * 60)) in all" : clock(model.passed) + " so far") + (model.running ? "" : " (paused)")))
        } else {
            items.append(label(model.hasTimer ? clock(model.remaining) + " left" + (model.running ? ", ends " + endTime : " (paused)")
                                              : "No timer running"))
        }
        items += [
            .separator(),
            ActionItem("New Time…", key: "t", modifiers: global) { [weak self] in self?.focusInput() },
            ActionItem("Hold a Thought…", key: "n", modifiers: global) { [weak self] in self?.holdThought() },
        ]
        if !thoughts.all.isEmpty { items.append(submenu("Thoughts", thoughtItems)) }
        if aims.now != nil, model.hasTimer { items.append(ActionItem("Did It") { [weak self] in self?.reached() }) }
        if model.finished {
            if canGoOn { items.append(ActionItem("Keep Going") { [weak self] in self?.keepGoing() }) }
            items.append(ActionItem("5 More Minutes") { [weak self] in self?.snooze() })
        } else if model.hasTimer {
            items += [
                ActionItem(model.running ? "Pause" : "Resume", key: "p", modifiers: global) { [weak self] in self?.togglePause() },
                ActionItem("End Timer") { [weak self] in self?.endTimer() },
            ]
        }
        items += [
            .separator(),
            ActionItem("Keep Me on Task", on: focus.on) { [weak self] in guard let self else { return }; setFocus(!focus.on); sounds.play(.tap); settings.refresh() },
        ]
        if focus.on, let p = focus.place, model.hasTimer, !model.finished {
            items.append(!focus.isMarked(p.id) ? ActionItem("\(p.name) Is Not for Work") { [weak self] in self?.focus.mark(p) }
                                                         : ActionItem("Allow \(p.name) Again") { [weak self] in self?.focus.unmark(p.id) })
        }
        items += [
            .separator(),
            ActionItem("Today: \(game.today.count) of \(game.size.rawValue) Sessions…", key: "d") { [weak self] in self?.openToday() },
            submenu("Working On", game.labels.map { l in
                let item = ActionItem(l.name, on: !game.onBreak && l == game.label) { [weak self] in self?.today.choose(l) }
                item.image = Icon.menu(l.icon)
                return item
            }),
            .separator(),
            ActionItem(panel.isVisible ? "Hide Timer" : "Show Timer", key: "h", modifiers: global) { [weak self] in self?.toggleVisible() },
            ActionItem("Settings…", key: ",") { [weak self] in self?.openSettings() },
            .separator(),
            NSMenuItem(title: "Quit Pip the Timer", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"),
        ]
        items.forEach(menu.addItem)
    }

    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        let menu = NSMenu()
        if model.finished { menu.addItem(ActionItem(model.calm ? "Done" : "Stop Alarm") { [weak self] in self?.stopAlarm() }); menu.addItem(.separator()) }
        if model.lastDuration > 0, !model.running {
            menu.addItem(ActionItem("Start \(shortDuration(model.lastDuration)) Again") { [weak self] in self?.startAgain() })
        }
        for m in presetMinutes { menu.addItem(ActionItem("Start \(m) min") { [weak self] in self?.startTimer(Double(m) * 60) }) }
        menu.addItem(.separator())
        if model.hasTimer, !model.finished {
            menu.addItem(ActionItem(model.running ? "Pause" : "Resume") { [weak self] in self?.togglePause() })
            menu.addItem(ActionItem("End Timer") { [weak self] in self?.endTimer() })
        }
        menu.addItem(ActionItem(panel.isVisible ? "Hide Timer" : "Show Timer") { [weak self] in self?.toggleVisible() })
        menu.addItem(ActionItem("Today…") { [weak self] in self?.openToday() })
        menu.addItem(ActionItem("Settings…") { [weak self] in self?.openSettings() })
        return menu
    }
}

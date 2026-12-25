import AppKit
import Carbon.HIToolbox

/// Floats above everything and never takes focus unless you are typing a time.
final class FloatingPanel: NSPanel {
    var wantsKeys: () -> Bool = { false }
    var onStopKey: () -> Bool = { false }
    /// Merely appearing must never take the keyboard, and macOS would hand it over if allowed to.
    /// Only a click or an explicit "type a time" sets this.
    var invited = false
    override var canBecomeKey: Bool { invited && wantsKeys() }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, [kVK_Escape, kVK_Return, kVK_Space, kVK_ANSI_KeypadEnter].contains(Int(event.keyCode)),
           onStopKey() { return }
        if event.type == .leftMouseDown, wantsKeys() { invited = true }
        super.sendEvent(event)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate, TimerViewDelegate {
    let defaults = UserDefaults.standard
    let model: TimerModel
    let sounds: SoundBoard
    let game: Game
    let focus: Focus
    let aims: Aims
    let deadlines: Deadlines
    let news = News()
    let backups: Backups
    let blocker: Blocker
    let weekly: Weekly
    private(set) lazy var carrier = Carrier(app: self)
    private(set) var panel: FloatingPanel!
    private(set) var view: TimerView!
    var themeMenu: NSMenu?

    private let menu = NSMenu()
    private var statusItem: NSStatusItem!
    private var statusText: String?, statusStill = false
    private var activity: NSObjectProtocol?
    private var previousApp: NSRunningApplication?
    private(set) lazy var welcome = Welcome(app: self)
    private(set) lazy var today = Today(app: self)
    private(set) lazy var settings = SettingsWindow(app: self)
    private var focusWhenActive = false
    /// The welcome was seen to the end. Until then, opening the app opens the welcome.
    var welcomed: Bool { get { defaults.bool(forKey: "welcomed") } set { defaults.set(newValue, forKey: "welcomed") } }
    /// Pip was introduced in version 5. Anyone who finished an earlier welcome sees just the new pages.
    var metPip: Bool { get { defaults.bool(forKey: "metPip") } set { defaults.set(newValue, forKey: "metPip") } }
    /// Pip walks along the timer. The home window has Pip either way.
    var pipOnTimer: Bool {
        get { defaults.object(forKey: "pip.timer") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "pip.timer"); dressPip() }
    }
    func dressPip() { view.wearing = pipOnTimer ? game.wearing : nil }
    private var dayShown = ""
    /// The last session was the one that finished the day.
    private(set) var dayDone = false
    private var quieted = false
    // For Placing.swift.
    var hideSizeLabel: DispatchWorkItem?, tiny: NSSize?

    override init() {
        SavedFrame.adoptOld(defaults)
        if let saved = defaults.array(forKey: "presets") as? [Int], !saved.isEmpty { presetMinutes = saved }
        model = TimerModel(defaults: defaults)
        sounds = SoundBoard(defaults: defaults)
        game = Game(defaults: defaults)
        focus = Focus(defaults: defaults)
        aims = Aims(defaults: defaults)
        deadlines = Deadlines(defaults: defaults)
        backups = Backups(defaults: defaults)
        blocker = Blocker(defaults: defaults)
        weekly = Weekly(defaults: defaults)
        super.init()
    }

    // MARK: Launch

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMainMenu()
        menu.delegate = self
        buildPanel()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "timer", accessibilityDescription: "Simple Timer")
        statusItem.button?.imagePosition = .imageLeft
        statusItem.button?.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        statusItem.menu = menu

        model.onChange = { [weak self] in self?.modelChanged() }
        model.onFinish = { [weak self] in self?.timeIsUp() }
        focus.onChange = { [weak self] in self?.focusChanged(from: $0, to: $1) }
        game.onBuilt = { [weak self] s in guard let self else { return }; weekly.finished(with: view.theme, at: s.at) }
        blocker.onCaught = { [weak self] in self?.caught($0) }
        blocker.onDenied = { [weak self] in self?.focus.blocked = $0 }
        focus.onBlocked = { [weak self] in self?.settings.refresh() }
        PipView.sound = { [weak self] in self?.sounds.play($0) }
        decorate()

        HotKeys.install([
            (kVK_ANSI_T, { [weak self] in self?.focusInput() }),
            (kVK_ANSI_H, { [weak self] in self?.toggleVisible() }),
            (kVK_ANSI_P, { [weak self] in
                guard let self else { return }
                if model.finished { stopAlarm() } else { togglePause() }
            }),
            (kVK_ANSI_Equal, { [weak self] in self?.bigger() }),
            (kVK_ANSI_Minus, { [weak self] in self?.smaller() }),
        ])

        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification,
                     NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.model.refresh(); self?.newDay() }
        }
        workspace.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] n in
            let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            if let app, app != .current { self?.previousApp = app }
            self?.blocker.check()
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in self?.keepOnScreen() }
        if let front = NSWorkspace.shared.frontmostApplication, front != .current { previousApp = front }

        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--start"), i + 1 < args.count, let d = parseDuration(args[i + 1]) {
            showPanel()
            aims.close(done: false, worked: 0)
            model.start(d)
        } else {
            backups.keep(game.day(Date()))
            _ = model.restore()
            if !model.hasTimer { game.onBreak = false; aims.close(done: false, worked: aims.now?.spent ?? 0) } // quit before saying how it went
            // A first run shows only the welcome. The timer joins at the end of it.
            if welcomed || model.hasTimer { showPanel() }
            if !welcomed || !metPip || !openedInBackground(args) {
                openHome(takeFocus: NSApp.isActive)
                focusWhenActive = !NSApp.isActive
            }
        }
        modelChanged()
        blocker.check()
        watchTheDay()
        QuietWindow.onClose = { [weak self] in
            guard let self, NSApp.isActive, ![welcome.window, today.window, settings.window, news.window].contains(where: { $0?.isVisible == true }) else { return }
            giveBackFocus()
        }
    }

    /// The day turns over at 4 in the morning, also with a window left open.
    private func watchTheDay() {
        dayShown = game.day(Date())
        let c = Calendar.current
        let next = c.nextDate(after: Date(), matching: DateComponents(hour: 4, minute: 0, second: 5), matchingPolicy: .nextTime) ?? Date(timeIntervalSinceNow: 86400)
        let t = Timer(fire: next, interval: 0, repeats: false) { [weak self] _ in self?.newDay(); self?.watchTheDay() }
        t.tolerance = 30
        RunLoop.main.add(t, forMode: .common)
    }
    func newDay() {
        let d = game.day(Date())
        guard d != dayShown else { return }
        dayShown = d
        backups.keep(d)
        decorate()
        today.refresh()
        view.refresh()
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.save()
        backups.keep(game.day(Date()))
    }

    /// After going back to a backup.
    func reload() {
        game.load(); aims.load(); deadlines.load()
        dressPip()
        view.refresh()
        today.show(takeFocus: true)
    }

    /// Opened at login, or on purpose without a window.
    private func openedInBackground(_ args: [String]) -> Bool {
        args.contains("--quiet") || NSAppleEventManager.shared().currentAppleEvent?
            .paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
    }

    /// Only takes the keyboard if you opened the app yourself, not when it starts in the background.
    func applicationDidBecomeActive(_ notification: Notification) {
        guard focusWhenActive else { return }
        focusWhenActive = false
        openHome(takeFocus: true)
    }

    /// Every click on the icon ends here, and always puts a window in the middle of the screen in front of everything.
    func openHome(takeFocus: Bool) {
        // Something to finish still wants its answer.
        if model.finished, aims.now == nil { sounds.stopAlarm(); model.reset() }
        guard welcomed, metPip else { return welcome.show(takeFocus: takeFocus) }
        if model.hasTimer { showPanel() }
        keepOnScreen()
        if settings.window?.isVisible == true { settings.show(takeFocus: takeFocus) } else { today.show(takeFocus: takeFocus) }
    }

    private func buildPanel() {
        let frame = NSRect(x: 0, y: 0, width: 230, height: 96)
        panel = FloatingPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.title = "Simple Timer"
        panel.delegate = self
        panel.wantsKeys = { [weak self] in self.map { $0.model.phase != .timer } ?? false }
        panel.onStopKey = { [weak self] in
            guard let self, model.finished else { return false }
            stopAlarm()
            return true
        }
        view = TimerView(model: model, theme: .named(defaults.string(forKey: "theme")), frame: frame)
        Look.wear(view.theme)
        view.delegate = self
        view.menu = menu
        panel.contentView = view
        panel.appearance = NSAppearance(named: view.theme.isLight ? .aqua : .darkAqua)

        putInPlace()
    }

    // MARK: Reacting to the model

    private func modelChanged() {
        // Still looking while Pip waits, to notice when you are back.
        focus.watch((model.running || model.held) && !resting)
        blocker.working = (model.running || model.held) && !resting
        view.aim = model.hasTimer && !model.finished ? aims.now?.text : nil
        view.refresh()
        if today.window?.isVisible == true { today.timeChanged() }
        let text = model.finished ? " done" : model.hasTimer ? " \(model.displayText)" : ""
        let still = model.hasTimer && !model.running && !model.finished
        if text != statusText || still != statusStill {
            statusText = text; statusStill = still
            // Updating the menu bar is the slowest part of a change, so the timer itself is drawn first.
            DispatchQueue.main.async { [weak self] in self?.setStatus(text, paused: still) }
        }
        // The screen may go dark, but the Mac stays up until the alarm has rung.
        if model.running, activity == nil {
            activity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Timer running")
        } else if !model.running, let a = activity {
            ProcessInfo.processInfo.endActivity(a)
            activity = nil
        }
    }

    /// The menu bar only has to make room again when the number of characters changes.
    func setStatus(_ text: String, paused: Bool = false) {
        guard let button = statusItem.button else { return }
        let name = paused ? "pause.circle" : "timer"
        if button.image?.name() != name {
            let i = NSImage(systemSymbolName: name, accessibilityDescription: paused ? "Simple Timer, paused" : "Simple Timer")
            i?.setName(name)
            button.image = i
        }
        let sameWidth = text.count == button.title.count
        button.title = text
        if !sameWidth {
            statusItem.length = text.isEmpty ? NSStatusItem.variableLength : ceil(button.intrinsicContentSize.width) + 4
        }
    }

    private func timeIsUp() {
        dropPlan()
        let before = game.goalMet, late = model.late, end = model.endedAt
        var built: Session?
        if let a = aims.now { // one home for one thing, however many rounds it takes
            if !a.built { built = game.finish(worked: a.before + model.worked, at: end) }
            if built != nil { aims.built() }
            aims.over(worked: model.worked)
            view.ending = .done
            quieted = false
        } else {
            view.ending = nil
            built = game.finish(worked: model.worked, at: end)
            view.rests = built != nil
        }
        dressPip()
        view.built = built?.icon
        game.onBreak = false
        view.refresh()
        dayDone = game.goalMet && !before
        if built != nil { backups.keep(game.day(Date())) }
        showPanel()
        if late, let end { // nobody was there, so no alarm now, only what happened
            let when = end.formatted(date: Calendar.current.isDateInToday(end) ? .omitted : .abbreviated, time: .shortened)
            today.note = "Time was up at \(when)" + (built.map { ". \(Int(($0.seconds / 60).rounded())) min counted" } ?? " while you were away")
            if aims.now == nil { model.reset() }
            welcomeHome(built, before)
            return
        }
        sounds.playAlarm()
        welcomeHome(built, before)
        let count = model.finishCount
        DispatchQueue.main.asyncAfter(deadline: .now() + 30) { [weak self] in
            guard let self, model.finished, model.finishCount == count, aims.now == nil || (view.ending == .done && !quieted) else { return }
            sounds.playAlarm()
        }
    }

    // MARK: Actions

    func startTimer(_ seconds: Double) { startTimer(seconds, remember: true) }

    /// `aim` is something to finish. Without one it is a plain timer.
    func startTimer(_ seconds: Double, remember: Bool, exact: Bool = false, aim: String? = nil) {
        sounds.stopAlarm()
        let before = game.goalMet, now = game.onBreak, asked = breakAsked
        game.onBreak = resting // what the last timer was, not what this one will be
        let built = bank(as: leaving?.label)
        game.onBreak = now
        breakAsked = false; leaving = nil; dayDone = false
        aims.close(done: false, worked: model.worked)
        view.praise = nil
        today.note = nil
        if let aim { aims.begin(aim, guess: seconds) }
        // A new timer in the middle of a break is work again, unless a break was asked for.
        if model.hasTimer, !model.finished, !asked { game.onBreak = false }
        focus.begin()
        model.start(seconds, remember: remember && !game.onBreak, exact: exact) // "Again" is always work
        view.field.stringValue = ""
        showPanel()
        sounds.play(.start)
        giveBackFocus()
        welcomeHome(built, before)
    }

    // MARK: Choosing the next one while this one runs

    /// The timer being replaced, while a new one is worked out: picking School or Break for the next one leaves this one as it was.
    private var leaving: (label: Label, rest: Bool)?
    /// A break was picked or typed for the next one.
    private var breakAsked = false
    /// "New time" was pressed in Today.
    var planning: Bool { leaving != nil }
    /// What runs now is a break, whatever comes next.
    var resting: Bool { leaving?.rest ?? game.onBreak }
    /// After a break comes work, unless a break is picked again.
    func planNext() {
        leaving = (game.label, game.onBreak)
        if model.hasTimer, !model.finished { game.onBreak = false }
    }
    func planBreak(_ on: Bool) { game.onBreak = on; breakAsked = on }
    /// Never mind, or this one ended first.
    func dropPlan() {
        guard let was = leaving else { return }
        leaving = nil; breakAsked = false
        game.label = was.label; game.onBreak = was.rest
    }

    func startAgain() {
        if model.lastDuration > 0 { startTimer(model.lastDuration) } else { focusInput() }
    }

    func snooze() {
        guard aims.now != nil else { return startTimer(300, remember: false) }
        sounds.stopAlarm() // the same thing, a little longer
        aims.again(worked: model.worked)
        model.start(Aims.last, remember: false)
        sounds.play(.start)
    }

    func openToday() { sounds.play(.tap); today.show(takeFocus: true) }

    /// `old` is the window it takes over from: the two cross over instead of one blinking out before the other.
    func openSettings(over old: NSWindow? = nil) {
        sounds.play(.tap)
        settings.show(takeFocus: true)
        guard let old, let new = settings.window else { return }
        guard Stage.moves, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return old.close() }
        new.alphaValue = 0
        NSAnimationContext.runAnimationGroup({ c in
            c.duration = 0.16
            c.timingFunction = CAMediaTimingFunction(name: .easeOut)
            new.animator().alphaValue = 1
            old.animator().alphaValue = 0
        }, completionHandler: { new.alphaValue = 1; old.close(); old.alphaValue = 1 })
    }

    /// Picking an alarm plays it, so there is no separate preview button.
    func setAlarm(_ alarm: Alarm?) {
        sounds.alarm = alarm
        if alarm == nil { sounds.play(.tap) } else { sounds.playAlarm() }
        settings.refresh()
    }

    func setPresets(_ minutes: [Int]) {
        presetMinutes = minutes.isEmpty ? standardPresets : minutes
        defaults.set(presetMinutes, forKey: "presets")
        view.makeChips()
    }

    // MARK: Something to finish

    /// Work that ends early still counts, from ten minutes on. Only the time really worked goes in.
    private func bank(as was: Label? = nil) -> Session? {
        guard model.hasTimer, !model.finished, aims.now?.built != true else { return nil }
        return game.finish(worked: (aims.now?.before ?? 0) + model.worked, label: was)
    }
    /// Today comes up by itself only when there is something to see.
    private func welcomeHome(_ built: Session?, _ before: Bool) {
        guard built != nil else { return }
        dressPip()
        if today.window?.isVisible == true || (game.goalMet && !before) || game.newGift != nil { today.show(takeFocus: false, built: true) }
    }

    /// Finished it, early or on time: a flag goes up on its home.
    func reached() {
        guard let a = aims.now else { return resetTimer() }
        dropPlan()
        sounds.stopAlarm()
        let worked = model.worked, before = game.goalMet
        var built: Session?
        if a.built { game.plantFlag() } else { built = game.finish(worked: a.before + worked, done: true) }
        let spent = aims.close(done: true, worked: worked)?.spent ?? worked
        game.onBreak = false
        dressPip()
        model.reset()
        view.praise = "Finished in \(max(1, Int((spent / 60).rounded()))) min"
        sounds.play(dayDone || game.goalMet && !before ? .day : .done)
        dayDone = false
        if built == nil { today.refresh() } else { welcomeHome(built, before) }
        giveBackFocus()
    }

    /// The two buttons once the time is up.
    func ended(_ first: Bool) {
        guard let a = aims.now, let asked = view.ending else { if first { stopAlarm() } else if view.rests { sounds.stopAlarm(); begin("break") } else { startAgain() }; return }
        sounds.stopAlarm()
        if asked == .done {
            if first { return reached() }
            sounds.play(.tap)
            view.ending = .moveOn(a.round == 1 ? 10 : 5)
        } else if first { stopAlarm() } else {
            aims.again(worked: model.worked)
            model.start(a.round == 1 ? Aims.more : Aims.last, remember: false)
            sounds.play(.start)
            giveBackFocus()
        }
    }

    /// What a typed phrase will do, in words. Shown while typing.
    func describe(_ typed: String) -> String {
        let (words, icon) = explain(typed)
        view.noteIcon = icon
        return words
    }

    func explain(_ typed: String) -> (String, icon: String?) {
        guard !typed.trimmingCharacters(in: .whitespaces).isEmpty else { return ("", nil) }
        var text = typed, icon: String?
        if let (time, aim) = splitAim(typed, game), time.isEmpty || understand(time) != nil {
            if case .label(let l)? = game.purpose(in: typed)?.0 { icon = l.icon }
            let s = understand(time)?.seconds ?? (model.lastDuration > 0 ? model.lastDuration : 1500)
            return ("\(spoken(s < 60 ? s : (s / 60).rounded() * 60)): \(aim)", icon ?? "flag")
        }
        if let (purpose, rest) = game.purpose(in: typed) {
            text = rest
            icon = if case .label(let l) = purpose { l.icon } else { "cup" }
        }
        if text.isEmpty, icon == "cup" { return (spoken(.run(Game.rest, exact: false)), icon) }
        if text.isEmpty { return (spoken(.run(model.lastDuration > 0 ? model.lastDuration : 1500, exact: false)), icon) }
        return (understand(text).map { spoken($0) } ?? "Try 25, 1h 30m or 3:45pm", icon)
    }

    /// Whether typing this would start or change a timer.
    func explains(_ typed: String) -> Bool {
        if splitAim(typed, game) != nil { return true }
        let text = game.purpose(in: typed)?.1 ?? typed
        guard !text.isEmpty else { return true }
        switch understand(text) {
        case nil: return false
        case .add(let d): return d > 0 || model.hasTimer
        default: return true
        }
    }

    func submit(_ typed: String) { if !begin(typed) { view.field.currentEditor()?.selectAll(nil) } }

    /// Does what was typed. False if it made no sense.
    @discardableResult
    func begin(_ typed: String, aim: String? = nil) -> Bool {
        var text = typed, aim = aim
        let planned = planning
        if !planned { planNext() }
        /// Nothing new starts after all, so what runs stays what it was.
        func stay() { if planned { dropPlan() } else if let was = leaving { game.onBreak = was.rest; leaving = nil; breakAsked = false } }
        if let split = splitAim(typed, game) {
            if aim == nil { aim = split.aim }
            text = split.time
            game.onBreak = false
            if case .label(let l)? = game.purpose(in: typed)?.0 { game.label = l }
        } else if let (purpose, rest) = game.purpose(in: typed), rest.isEmpty || understand(rest) != nil {
            if case .label(let l) = purpose { game.label = l; game.onBreak = false } else { game.onBreak = true; breakAsked = true }
            text = rest
            if rest.isEmpty, breakAsked { startTimer(Game.rest); return true }
            if rest.isEmpty, model.lastDuration == 0 { startTimer(1500, remember: true, aim: aim); return true }
        }
        if text.trimmingCharacters(in: .whitespaces).isEmpty {
            if game.onBreak { startTimer(Game.rest); return true }
            if model.lastDuration > 0 || aim != nil { startTimer(model.lastDuration > 0 ? model.lastDuration : 1500, remember: true, aim: aim); return true }
        } else if let request = understand(text) {
            switch request {
            case .run(let d, let exact): startTimer(d, remember: true, exact: exact, aim: aim); return true
            case .until(let d): startTimer(d, remember: false, aim: aim); return true
            case .add(let d) where model.hasTimer:
                stay()
                model.add(d)
                model.editing = false
                view.field.stringValue = ""
                sounds.play(.tap)
                giveBackFocus()
                return true
            case .add(let d):
                if d > 0 { startTimer(d, remember: true, aim: aim); return true }
            }
        }
        if !planned { stay() }
        sounds.play(.reject)
        return false
    }

    /// The timer glides from the middle of the screen to its place once, so you see where it lives.
    func arrive(from middle: NSPoint) {
        let home = panel.frame
        showPanel()
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        panel.setFrameOrigin(NSPoint(x: middle.x - home.width / 2, y: middle.y - home.height / 2))
        NSAnimationContext.runAnimationGroup({ c in
            c.duration = 0.55
            c.timingFunction = CAMediaTimingFunction(controlPoints: 0.5, 0, 0.1, 1)
            panel.animator().setFrame(home, display: true)
        })
    }

    func focusInput() {
        sounds.play(.tap)
        openInput()
    }

    private func openInput() {
        if model.finished { sounds.stopAlarm(); aims.close(done: false, worked: model.worked); model.reset() }
        view.field.stringValue = ""
        model.editing = true
        panel.invited = true
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(view.field)
        view.refresh()
    }

    func cancelInput() {
        view.field.stringValue = ""
        if model.hasTimer { model.editing = false }
        giveBackFocus()
    }

    func togglePause() {
        guard model.hasTimer, !model.finished else { return }
        let wasRunning = model.running
        // Carrying on while Pip waits means it was work after all.
        if model.held { focus.forgive(); carrier.leave(); if model.running { return } }
        model.togglePause()
        sounds.play(wasRunning ? .pause : .start)
    }

    // MARK: Staying on task

    private func focusChanged(from old: Focus.State, to new: Focus.State) {
        if case .asking(let p) = new {
            view.question = p.name
            showPanel()
        } else { view.question = nil }
        if case .away(let p) = new {
            if model.running { model.hold() }
            if case .away = old { return } // one trip for each time you drift
            carryBack(from: p)
        } else if model.held {
            model.unhold()
            if carrier.step == .wait { carrier.leave() } // back by yourself
        }
    }

    /// Pip takes the pointer in the settings, by itself unless switched off.
    var pipTakesPointer: Bool {
        get { defaults.object(forKey: "pip.pointer") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "pip.pointer") }
    }
    /// Pip takes you back to where you were working and says why it matters.
    private func carryBack(from p: Focus.Place) {
        let titles = ["Hey. Back we go.", "Again? Come on.", "I can do this all day."], strayed = focus.strayed
        carry(titles[min(max(focus.drifts, 1), titles.count) - 1], why(p.name)) { [weak self] in
            guard let self else { return }
            sounds.play(.tap)
            focus.excuse(p)
            strayed?.open()
        }
    }
    private func why(_ place: String) -> String {
        if let d = deadlines.next(for: game.label.name) { return deadlines.nudge(d) }
        if let a = aims.now { return "“\(a.text)” isn't done yet." }
        return place + " can wait."
    }
    private func carry(_ title: String, _ reason: String, forWork: (() -> Void)? = nil) {
        let work = focus.work
        carrier.show(.init(title: title, reason: reason), from: panel.frame, takes: pipTakesPointer && work != nil,
                     target: { work.flatMap { Carrier.window(of: $0.app) } }, forWork: forWork) { work?.open() }
    }
    /// From Settings: the real thing, only to the timer instead of to your work.
    func tryCarrying() {
        showPanel()
        carrier.show(.init(title: "Like that.", reason: "Move the mouse and I let go.", look: .happy), from: panel.frame, takes: true, target: { [weak self] in self?.panel.frame }) {}
    }
    private var lastCaught = -1000.0
    /// A blocked site was opened. The page is gone already; with a timer running Pip takes you back as well.
    func caught(_ name: String) {
        guard focus.on, model.running, focus.work != nil, carrier.step == .none, Focus.now - lastCaught > 15 else { return }
        lastCaught = Focus.now
        carry("Not \(name).", why(name))
    }

    /// The Mac asks its own question about websites the first time this is switched on.
    func setFocus(_ on: Bool) {
        focus.on = on
        if on { focus.askPermission() }
        focus.watch((model.running || model.held) && !resting)
    }

    func answer(_ work: Bool) {
        sounds.play(.tap)
        focus.answer(work)
    }

    func addTime(_ seconds: Double, scrolling: Bool = false) {
        // Scrolling can shorten a timer but never end it by accident.
        if scrolling, seconds < 0, model.remaining + seconds < 60 {
            guard model.remaining > 60 else { return }
            model.add(60 - model.remaining)
        } else { model.add(seconds) }
        sounds.play(scrolling ? (seconds > 0 ? .up : .down) : .tap)
    }

    func resetTimer() {
        dropPlan()
        let before = game.goalMet, built = bank()
        game.onBreak = false
        aims.close(done: false, worked: model.worked)
        model.reset()
        sounds.play(.pause)
        welcomeHome(built, before)
    }

    func stopAlarm() {
        guard model.finished else { return }
        sounds.stopAlarm()
        // The first tap anywhere only quiets it, so the answer is never lost by accident.
        if aims.now != nil, view.ending == .done, !quieted { quieted = true; return }
        quieted = false
        aims.close(done: false, worked: model.worked)
        model.reset()
        sounds.play(dayDone ? .day : .pause)
        dayDone = false
        giveBackFocus()
    }

    func stepped(up: Bool) { sounds.play(up ? .up : .down) }

    /// The ones to pick from: always there, here this week, and yours.
    var themes: (always: [Theme], week: [Theme], mine: [Theme]) {
        (Theme.originals, Weekly.now(game.now()).themes, weekly.mine(game.now(), on: view.theme))
    }
    func setTheme(_ theme: Theme) {
        view.theme = theme
        Look.wear(theme)
        defaults.set(theme.rawValue, forKey: "theme")
        sounds.play(.tap)
        settings.refresh()
        if settings.window?.isVisible != true { today.refresh() }
    }

    // MARK: Showing and hiding

    private func showPanel() { if !panel.isVisible { panel.orderFrontRegardless() } }

    func hideTimer() {
        panel.orderOut(nil)
    }

    func toggleVisible() {
        if panel.isVisible { hideTimer() } else { showPanel() }
    }

    /// Lets the app you were using have the keyboard again.
    private func giveBackFocus() {
        panel.makeFirstResponder(nil)
        panel.invited = false
        if panel.isKeyWindow {
            panel.orderOut(nil)
            panel.orderFrontRegardless()
        }
        if NSApp.isActive, let app = previousApp, !app.isTerminated {
            NSApp.yieldActivation(to: app)
            app.activate(from: .current)
        }
    }

    func windowDidResignKey(_ notification: Notification) {
        panel.invited = false
        if model.editing, model.hasTimer { model.editing = false }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        openHome(takeFocus: true)
        return false
    }
}

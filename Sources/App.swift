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
    let paper: Paper
    let thoughts: Thoughts
    private(set) lazy var tray = Tray(app: self)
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
    /// What this stretch of work has built already. Going on makes it bigger instead of building another.
    private var standing: Session? {
        didSet { if let s = standing { defaults.set(s.at.timeIntervalSince1970, forKey: "saved.standing") } else { defaults.removeObject(forKey: "saved.standing") } }
    }
    /// Looks in after the end, for as long as it is news.
    private var watching: Timer?
    /// The timer that ended was a break.
    private var brokeOff = false
    /// You said to keep going, so only you say when it stops. `touched` is what had been worked when the Mac was last touched.
    private var stayed = false, touched: Double?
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
        paper = Paper(defaults: defaults)
        thoughts = Thoughts(defaults: defaults)
        super.init()
    }

    // MARK: Launch

    func applicationDidFinishLaunching(_ notification: Notification) {
        // The same app under its old name, Simple Timer, still open: it steps aside, so the two never write over each other.
        if let me = Bundle.main.bundleIdentifier {
            for other in NSRunningApplication.runningApplications(withBundleIdentifier: me) where other != .current { other.terminate() }
        }
        buildMainMenu()
        menu.delegate = self
        buildPanel()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "timer", accessibilityDescription: "Pip the Timer")
        statusItem.button?.imagePosition = .imageLeft
        statusItem.button?.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        statusItem.menu = menu

        model.onChange = { [weak self] in self?.modelChanged() }
        model.onFinish = { [weak self] in self?.timeIsUp() }
        focus.onChange = { [weak self] in self?.focusChanged(from: $0, to: $1) }
        game.onBuilt = { [weak self] s in guard let self else { return }; weekly.finished(with: view.theme, at: s.at); game.remember(s.at) }
        paper.now = { [weak self] in self?.game.now() ?? Date() }
        paper.busy = { [weak self] in self.map { $0.model.hasTimer && !$0.model.finished && !$0.resting } ?? true }
        paper.changed = { [weak self] in self?.today.paperCame() }
        Daily.moment = { [weak self] d in self.flatMap { Moments.on(d, for: $0.paper.topics) } }
        blocker.onCaught = { [weak self] in self?.caught($0) }
        blocker.onDenied = { [weak self] in self?.focus.heard($0, denied: $1) }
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
            (kVK_ANSI_N, { [weak self] in self?.holdThought() }),
        ])

        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification,
                     NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.model.refresh(); self?.newDay(); self?.watchTheDay() }
        }
        // The clock was set, or the Mac is somewhere else in the world.
        for name in [NSNotification.Name.NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.clockChanged() }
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
            let at = defaults.double(forKey: "saved.standing")
            standing = game.sessions.last { abs($0.at.timeIntervalSince1970 - at) < 0.01 }
            _ = model.restore()
            if !model.hasTimer { standing = nil; game.onBreak = false; aims.close(done: false, worked: aims.now?.spent ?? 0) } // quit before saying how it went
            // A first run shows only the welcome. The timer joins at the end of it.
            if welcomed || model.hasTimer { showPanel() }
            if !welcomed || !metPip || !openedInBackground(args) {
                openHome(takeFocus: NSApp.isActive)
                focusWhenActive = !NSApp.isActive
            }
        }
        modelChanged()
        blocker.check()
        dayShown = game.day(game.now())
        watchTheDay()
        QuietWindow.onClose = { [weak self] in
            if self?.today.window?.isVisible != true { self?.dropOffer() }
            guard let self, NSApp.isActive, ![welcome.window, today.window, settings.window, news.window].contains(where: { $0?.isVisible == true }) else { return }
            giveBackFocus()
        }
    }

    /// The day turns over at 4 in the morning, also with a window left open. A look every half hour keeps the light in an open town right,
    /// and finds the new day by itself should the clock have been moved or the Mac have slept through it.
    private var nextLook: Timer?
    private func watchTheDay() {
        nextLook?.invalidate()
        let c = Calendar.current
        let next = c.nextDate(after: Date(), matching: DateComponents(hour: 4, minute: 0, second: 5), matchingPolicy: .nextTime) ?? Date(timeIntervalSinceNow: 86400)
        let t = Timer(fire: min(next, Date(timeIntervalSinceNow: 1800)), interval: 0, repeats: false) { [weak self] _ in self?.newDay(); self?.watchTheDay() }
        t.tolerance = 30
        RunLoop.main.add(t, forMode: .common)
        nextLook = t
    }
    func clockChanged() {
        NSTimeZone.resetSystemTimeZone()
        if game.calendar.timeZone != .current { game.moved(); dayShown = "" }
        newDay()
        watchTheDay()
    }
    func newDay() {
        let d = game.day(game.now())
        guard d != dayShown else { return today.look() }
        dayShown = d
        backups.keep(d)
        decorate()
        view.praise = nil; record = nil // what was said yesterday
        today.newDay()
        settings.refresh() // another week, other themes
        view.refresh()
    }

    func applicationWillTerminate(_ notification: Notification) {
        if view?.holding == true { endHolding(keep: true) } // half a thought is still one
        model.save()
        backups.keep(game.day(Date()))
    }

    /// After going back to a backup.
    func reload() {
        let held = thoughts.waiting
        game.load(); aims.load(); deadlines.load(); thoughts.load(); thoughts.keep(held)
        decorate()
        view.refresh()
        settings.refresh()
        today.startOver()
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
        if model.finished, aims.now == nil { let home = standing; sounds.stopAlarm(); model.reset(); standing = nil; sayRecord(home) }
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
        panel.title = "Pip the Timer"
        panel.delegate = self
        panel.wantsKeys = { [weak self] in self.map { $0.model.phase != .timer || $0.view.holding } ?? false }
        panel.onStopKey = { [weak self] in
            guard let self, model.finished, !view.holding else { return false }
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
        if model.running, model.remaining < 5 { _ = Calls.known } // the answer takes a moment, and the end needs it
        if left() { return }
        view.refresh()
        if today.window?.isVisible == true { today.timeChanged() }
        let text = model.finished ? " done" : model.hasTimer ? " \(model.displayText)" : ""
        let still = model.hasTimer && !model.running && !model.finished
        if text != statusText || still != statusStill {
            statusText = text; statusStill = still
            // Updating the menu bar is the slowest part of a change, so the timer itself is drawn first.
            DispatchQueue.main.async { [weak self] in self?.setStatus(text, paused: still) }
        }
        // The screen may go dark, but the Mac stays up until the alarm has rung. Counting up has none to wait for.
        if model.running, !model.open, activity == nil {
            activity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Timer running")
        } else if !model.running || model.open, let a = activity {
            ProcessInfo.processInfo.endActivity(a)
            activity = nil
        }
    }

    /// The menu bar only has to make room again when the number of characters changes.
    func setStatus(_ text: String, paused: Bool = false) {
        guard let button = statusItem.button else { return }
        let name = paused ? "pause.circle" : "timer"
        if button.image?.name() != name {
            let i = NSImage(systemSymbolName: name, accessibilityDescription: paused ? "Pip the Timer, paused" : "Pip the Timer")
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
        // You are typing the next one right now. Then that goes on, or Return would only stop the alarm.
        let typed = panel.isKeyWindow && panel.invited && !view.holding && min(carrier.hands.pressed, carrier.hands.moved) < 10 ? view.field.stringValue : ""
        dropPlan()
        let wasBreak = resting
        let before = game.goalMet, late = model.late, end = model.endedAt
        let (home, new) = earn(at: end)
        aims.over(worked: model.worked)
        view.ending = aims.now == nil ? nil : .done
        view.rests = home != nil
        view.built = home?.icon
        quieted = false; stayed = false
        record = word(for: home)
        view.finishing = new == nil ? .hop : game.finishing
        game.onBreak = false
        brokeOff = wasBreak
        dressPip()
        view.refresh()
        dayDone = game.goalMet && !before
        if new != nil { backups.keep(game.day(Date())) }
        showPanel()
        if !wasBreak { tray.show(thoughts.waiting) }
        if late || model.calm, let end { // nobody was there, so no alarm now, only what happened
            let when = end.formatted(date: Calendar.current.isDateInToday(end) ? .omitted : .abbreviated, time: .shortened)
            today.note = (model.calm ? "Stopped at " : "Time was up at ") + when + (home.map { ". \(Int(($0.seconds / 60).rounded())) min counted" } ?? " while you were away")
            if aims.now == nil { model.reset(); standing = nil }
            welcomeHome(new, before)
            if aims.now == nil { sayRecord(home) }
            return
        }
        // No window comes up in the middle of a call. What it brought is there the next time you open Today.
        let quiet = Calls.known == true && today.window?.isVisible != true
        if !typed.isEmpty {
            if !quiet { welcomeHome(new, before) }
            openInput()
            view.field.stringValue = typed
            view.field.currentEditor()?.selectedRange = NSRange(location: (typed as NSString).length, length: 0)
            view.refresh()
            return sounds.play(.done)
        }
        sounds.playAlarm()
        if NSWorkspace.shared.isVoiceOverEnabled { // the timer never takes the keyboard, so it is said
            NSAccessibility.post(element: panel, notification: .announcementRequested, userInfo: [.announcement: wasBreak ? "Break is over" : "Time's up", .priority: NSAccessibilityPriorityLevel.high.rawValue])
        }
        if !quiet { welcomeHome(new, before) }
        if wasBreak { breakOver() } else { lookIn(working: home != nil || aims.now != nil) }
    }

    // MARK: After the end

    /// What to make of someone once the time is up. Working right on is an answer too, and then nothing asks again.
    /// `idle` is how long nobody touched the Mac, `since` how long ago the time was up or you last touched the timer.
    enum After: Equatable { case wait, goOn, ring, enough }
    static func after(since: Double, idle: Double, rang: Bool, drifting: Bool, pointing: Bool, call: Bool?) -> After {
        if since > TimerModel.gap { return .enough }
        if since >= 30, !rang, idle >= since - 1, call == false { return .ring } // you may not have heard it
        if since >= 20, idle < 10, !drifting, !pointing { return .goOn }
        return .wait
    }
    /// Real work can go on. Tea cannot.
    private func lookIn(working: Bool) {
        ended = (model.finishCount, working, false, .unknown)
        quietedAt = 0
        watching?.invalidate()
        let t = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.lookNow() }
        RunLoop.main.add(t, forMode: .common)
        watching = t
    }
    private var ended: (count: Int, working: Bool, rang: Bool, place: Focus.Whereabouts) = (-1, false, false, .unknown)
    /// Seconds after the end when the first tap quieted it.
    private var quietedAt = 0.0
    func lookNow() {
        guard watching != nil else { return }
        func enough() { watching?.invalidate(); watching = nil }
        guard model.rings, model.finishCount == ended.count else { return enough() }
        if focus.on { focus.whereabouts { [weak self] in self?.ended.place = $0 } }
        let hands = carrier.hands
        switch Self.after(since: model.sinceEnd - quietedAt, idle: min(hands.pressed, hands.moved), rang: ended.rang || quieted, drifting: ended.place == .drifting, pointing: view.pointed, call: Calls.known) {
        case .wait: break
        case .enough: enough()
        case .ring: ended.rang = true; sounds.playAlarm()
        case .goOn: if ended.working { enough(); goOn() }
        }
    }

    /// Stays in it: the timer counts up from its end, quietly, and all of it is the same session.
    private func goOn() {
        sounds.stopAlarm()
        aims.on()
        touched = nil
        tray.hide()
        model.goOn(here: true)
    }
    var canGoOn: Bool { model.finished && !brokeOff }
    func keepGoing() {
        guard canGoOn else { return }
        goOn()
        stayed = true
        sounds.play(.start)
        giveBackFocus()
    }

    /// Whether the extra time is over, because nobody is there any more. It counts up to the last key or click, and says nothing.
    private func left() -> Bool {
        guard model.over, model.running, !stayed else { return false }
        let idle = min(carrier.hands.pressed, carrier.hands.moved)
        if touched == nil || idle < 5 { touched = model.worked - min(idle, 5) }
        guard let touched, model.worked - touched >= Self.gone else { return false }
        stop(idle: model.worked - touched)
        return true
    }
    /// Nobody touches a Mac they work on for longer than this very often.
    static let gone = 300.0

    /// The end of one that counts up. What was worked is earned, and a break is offered.
    func stopped() { stop() }
    /// From a menu. With something to finish it ends without having got there, and counts all the same.
    func endTimer() { if model.open, aims.now == nil { stop() } else { resetTimer() } }
    private func stop(idle: Double? = nil) {
        guard model.open, !model.finished else { return resetTimer() }
        dropPlan()
        let before = game.goalMet
        // A break, or too short to have built anything.
        guard aims.now != nil || standing != nil || !resting && model.worked - (idle ?? 0) >= Game.shortest - 1 else { return resetTimer() }
        model.stop(idle: idle ?? 0)
        let (home, new) = earn(at: model.endedAt)
        aims.over(worked: model.worked)
        view.ending = aims.now == nil ? nil : .done
        view.rests = home != nil
        view.built = home?.icon
        view.finishing = new == nil ? .hop : game.finishing
        record = word(for: home)
        quieted = false; brokeOff = false
        dressPip()
        view.refresh()
        if new != nil { backups.keep(game.day(Date())) }
        dayDone = game.goalMet && !before
        tray.show(thoughts.waiting)
        if idle == nil { sounds.play(dayDone ? .day : .done); dayDone = false }
        welcomeHome(new, before)
    }

    /// Puts what was worked into the town: something new the first time, and after that the same thing, bigger.
    /// `home` is what stands there now, `new` only when it was not there before.
    private func earn(as label: Label? = nil, done: Bool = false, at end: Date? = nil) -> (home: Session?, new: Session?) {
        let worked = (aims.now?.before ?? 0) + model.worked
        if let s = standing {
            standing = game.grow(s, to: worked) ?? s
            if done { standing = game.plantFlag(on: s) ?? standing }
            return (standing, nil)
        }
        if aims.now?.built == true { return (nil, nil) } // taken away again in Today, before the app was opened anew
        standing = game.finish(worked: worked, label: label, done: done, at: end)
        if standing != nil { aims.built() }
        return (standing, standing)
    }

    // MARK: Actions

    func startTimer(_ seconds: Double) { startTimer(seconds, remember: true) }

    /// `aim` is something to finish. Without one it is a plain timer.
    /// `open` counts up, and then the time is only what the bar fills toward.
    func startTimer(_ seconds: Double, remember: Bool, exact: Bool = false, aim: String? = nil, open: Bool = false) {
        if view.holding { endHolding(keep: true) }
        dropOffer()
        sounds.stopAlarm()
        let before = game.goalMet, now = game.onBreak, asked = breakAsked, worked = model.hasTimer && !model.finished && !resting
        game.onBreak = resting // what the last timer was, not what this one will be
        let built = bank(as: leaving?.label)
        game.onBreak = now
        breakAsked = false; leaving = nil; dayDone = false; standing = nil; stayed = false
        aims.close(done: false, worked: model.worked)
        view.praise = nil
        today.note = nil
        if game.onBreak { today.say(record: record) } // straight into a break, so it is told there
        record = nil
        if let aim { aims.begin(aim, guess: open ? 0 : seconds) }
        // A new timer in the middle of a break is work again, unless a break was asked for.
        if model.hasTimer, !model.finished, !asked { game.onBreak = false }
        // A break keeps the place you were working, so Pip can walk you back to it. Not when that was hours ago.
        if !game.onBreak || focus.date().timeIntervalSince(focus.workedAt) > 1200 { focus.begin() }
        if game.onBreak { paper.breakBegan() } else { paper.workBegan() }
        model.start(seconds, remember: remember && !game.onBreak, exact: exact, open: open) // "Again" is always work
        view.field.stringValue = ""
        showPanel()
        // A break is the time for what you put aside. The next session is not.
        if !game.onBreak { tray.tuck() } else if worked { tray.show(thoughts.waiting) }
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

    /// The same thing, a little longer. That goes for a break as well.
    func snooze() {
        guard model.finished else { return }
        if brokeOff { game.onBreak = true; return startTimer(Aims.last, remember: false) }
        sounds.stopAlarm(); tray.hide()
        defer { giveBackFocus() }
        guard aims.now != nil else { model.goOn(for: Aims.last); return sounds.play(.start) }
        aims.again(worked: model.worked)
        model.start(Aims.last, remember: false)
        sounds.play(.start)
    }

    /// A page in the browser. The tests put their own here.
    var openPage: (URL) -> Void = { NSWorkspace.shared.open($0) }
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
        model.hasTimer && !model.finished ? earn(as: was).new : nil
    }
    /// Today comes up by itself only when there is something to see.
    /// `said` is when the timer has the word about a record already.
    private func welcomeHome(_ built: Session?, _ before: Bool, said: Bool = false) {
        guard built != nil else { return }
        dressPip()
        if today.window?.isVisible == true || (game.goalMet && !before) || !game.got.isEmpty || game.came {
            today.show(takeFocus: false, built: true, said: said)
            if !said, let word = built.flatMap(game.record), today.note == word { told = built?.at; record = nil }
        }
    }

    /// Finished it, early or on time: a flag goes up on its home.
    func reached() {
        guard let a = aims.now else { return resetTimer() }
        dropPlan()
        sounds.stopAlarm()
        let worked = model.worked, before = game.goalMet
        let (home, built) = earn(done: true), spent = aims.close(done: true, worked: worked)?.spent ?? a.before + worked
        game.onBreak = false
        dressPip()
        model.reset(); standing = nil; record = nil
        view.praise = word(for: home) ?? "Finished in \(max(1, Int((spent / 60).rounded()))) min"
        sounds.play(dayDone || game.goalMet && !before ? .day : .done)
        dayDone = false
        tray.show(thoughts.waiting)
        if built == nil { today.refresh(); today.proud() } else { welcomeHome(built, before, said: true) }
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
            tray.hide()
            aims.again(worked: model.worked)
            model.start(a.round == 1 ? Aims.more : Aims.last, remember: false)
            sounds.play(.start)
            giveBackFocus()
        }
    }

    /// How long a session usually is for you.
    private var usual: Double { model.lastDuration >= Game.shortest ? model.lastDuration : 1500 }
    /// The label or break in what was typed, and the time in it: "open school" is open.
    func kind(_ typed: String) -> (Game.Purpose, rest: String)? {
        guard let (purpose, rest) = game.purpose(in: typed) else { return nil }
        let words = typed.lowercased().split(whereSeparator: \.isWhitespace)
        return (purpose, rest.isEmpty && (words.first == "open" || words.last == "open" || words.starts(with: ["count", "up"])) ? "open" : rest)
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
            if understand(time) == .open { return ("Open: \(aim)", icon ?? "flag") }
            let s = understand(time)?.seconds ?? (model.lastDuration > 0 ? model.lastDuration : 1500)
            return ("\(spoken(s < 60 ? s : (s / 60).rounded() * 60)): \(aim)", icon ?? "flag")
        }
        if let (purpose, rest) = kind(typed) {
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
        let text = kind(typed)?.rest ?? typed
        guard !text.isEmpty else { return true }
        switch understand(text) {
        case nil: return false
        case .add(let d): return d > 0 || model.hasTimer
        default: return true
        }
    }

    func submit(_ typed: String) {
        if view.holding { return holdThought(typed) }
        if typed.trimmingCharacters(in: .whitespaces).isEmpty, view.offer != nil, takeOffer() { return }
        if !begin(typed) { view.field.currentEditor()?.selectAll(nil) }
    }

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
        } else if let (purpose, rest) = kind(typed), rest.isEmpty || understand(rest) != nil {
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
            case .open: startTimer(game.onBreak ? Game.rest : usual, remember: false, aim: aim, open: true); return true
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
        if view.holding { endHolding(keep: true) }
        if model.finished { sounds.stopAlarm(); aims.close(done: false, worked: model.worked); model.reset(); standing = nil }
        view.field.stringValue = ""
        if let r = offer() { view.offer = (r.text, "Pick up yesterday’s goal? \(spoken(length(of: r)))") }
        model.editing = true
        panel.invited = true
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(view.field)
        view.refresh()
    }

    func cancelInput() {
        if view.holding { return holdThought(nil) }
        dropOffer()
        view.field.stringValue = ""
        if model.hasTimer { model.editing = false } else { sayRecord(nil) } // no break after all, so here
        giveBackFocus()
    }

    // MARK: A thought to hold

    /// Where the keyboard was, to put it back exactly there.
    private var keysWere: (window: NSWindow?, text: String, typing: Bool, shown: Bool)?

    /// Opens one line for what just came to mind. The same keys again put it away.
    func holdThought() {
        if view.holding { return holdThought(view.field.stringValue) }
        let mine = panel.isKeyWindow
        let own = NSApp.windows.first { $0 !== panel && $0.isKeyWindow }
        keysWere = (own, view.field.stringValue, mine && view.field.currentEditor() != nil, panel.isVisible)
        sounds.play(.tap)
        view.field.stringValue = ""
        view.holding = true
        panel.invited = true
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(view.field)
        view.refresh()
    }
    /// Return keeps it and Esc, which comes in as nil, does not. Either way you are back where you were.
    private func holdThought(_ typed: String?) {
        let were = keysWere
        endHolding(keep: typed != nil)
        sounds.play(typed?.contains { !$0.isWhitespace } == true ? .land : .tap)
        guard let were else { return giveBackFocus() }
        if were.typing { // half a time was typed here
            view.field.stringValue = were.text
            panel.invited = true
            panel.makeFirstResponder(view.field)
            view.field.currentEditor()?.selectedRange = NSRange(location: (were.text as NSString).length, length: 0)
            return view.refresh()
        }
        guard let own = were.window, own.isVisible else {
            giveBackFocus()
            if !were.shown, model.phase != .finished { panel.orderOut(nil) }
            return
        }
        panel.makeFirstResponder(nil); panel.invited = false
        (own as? QuietWindow)?.invited = true
        own.makeKey() // it still knows which field you were in
        if !were.shown, model.phase != .finished { panel.orderOut(nil) }
    }
    /// The line is gone again, and what was in it is kept or not. The keyboard stays where it is.
    private func endHolding(keep: Bool) {
        guard view.holding else { return }
        if keep { thoughts.hold(view.field.stringValue) }
        keysWere = nil
        view.field.stringValue = ""
        view.holding = false
    }

    // MARK: Yesterday's goal

    /// What was not finished yesterday, offered in the first place you type today. Once: typing over it, closing or starting anything ends it.
    private var offered: Aims.Record?
    func offer() -> Aims.Record? {
        if let offered { return offered }
        let today = game.day(game.now())
        guard aims.now == nil, defaults.string(forKey: "aims.offered") != today,
              let r = aims.unfinished(on: game.day(game.now().addingTimeInterval(-86400)), day: game.day) else { return nil }
        defaults.set(today, forKey: "aims.offered")
        offered = r
        return r
    }
    func dropOffer() { offered = nil; view?.offer = nil }
    func length(of r: Aims.Record) -> Double { r.guess >= 60 ? r.guess : usual }
    /// Picks it up again, for as long as it was meant to take.
    @discardableResult
    func takeOffer() -> Bool {
        guard let r = offered else { return false }
        startTimer(length(of: r), remember: false, aim: r.text)
        return true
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
        // Time was up already, so nothing is asked and nobody is fetched. The extra time just ends where you left.
        if model.over {
            if case .away = new { stop(idle: focus.stayed) }
            return
        }
        if case .asking(let p) = new {
            view.question = p.name
            showPanel()
        } else { view.question = nil }
        if case .away(let p) = new {
            if model.running { model.hold() }
            if case .away = old { return } // one trip for each time you drift
            carryBack(from: p)
        } else if model.held { model.unhold() }
    }

    /// Pip takes the pointer in the settings, by itself unless switched off.
    var pipTakesPointer: Bool {
        get { defaults.object(forKey: "pip.pointer") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "pip.pointer") }
    }
    /// Pip takes you back to where you were working and says why it matters.
    private func carryBack(from p: Focus.Place) {
        let titles = ["Pip to the rescue!", "I saved your spot.", "Room for two!"], strayed = focus.strayed
        // Back by yourself, ended or paused by hand: then there is nothing to fetch you from.
        let still: () -> Carrier.Moment = { [weak self] in if let self, model.held, case .away = focus.state { .still(Carrier.pause) } else { .never } }
        carry(titles[min(max(focus.drifts, 1), titles.count) - 1], why(p.name), when: still) { [weak self] in
            guard let self else { return }
            sounds.play(.tap)
            focus.excuse(p)
            strayed?.open()
        }
    }
    private func why(_ place: String) -> String {
        if let d = deadlines.next(for: game.label.name) { return deadlines.nudge(d) }
        if let a = aims.now { return "We left off at “\(a.text)”." }
        return "Let's come back to \(place) later."
    }
    private func carry(_ title: String, _ reason: String, patience: Double = 60, when: @escaping () -> Carrier.Moment, forWork: (() -> Void)? = nil) {
        let work = focus.work.flatMap { $0.gone ? nil : $0 }
        // A thought that is being typed goes first, also when you stop to think.
        let when: () -> Carrier.Moment = { [weak self] in let m = when(); return self?.view.holding == true && m != .never ? .soon : m }
        carrier.show(.init(title: title, reason: reason), from: panel.frame, takes: pipTakesPointer && work != nil, patience: patience, when: when,
                     target: { work.flatMap { Carrier.window(of: $0.app) } }, forWork: forWork) { work?.open() }
    }
    /// A break has ended: Pip walks you back to what you were working on, unless you are there already or busy with something.
    /// It is this break's end only: Done, another timer or a Mac that slept through it, and nothing comes.
    private func breakOver() {
        guard focus.on, carrier.step == .none, model.sinceEnd < Self.fresh else { return }
        let count = model.finishCount, now = carrier.now
        var place = Focus.Whereabouts.unknown, asked = -1.0
        let when: () -> Carrier.Moment = { [weak self] in
            guard let self, focus.on, model.finished, model.finishCount == count, model.sinceEnd < Self.fresh, let work = focus.work, !work.gone else { return .never }
            // The alarm has its moment first. Where you are is asked again as long as Pip is waiting.
            if now() - asked >= 0.5 { asked = now(); focus.whereabouts { place = $0 } }
            guard model.sinceEnd >= 1.2 else { return .soon }
            return switch place {
            case .back: .never
            case .unknown: .soon
            case .drifting: .still(Carrier.pause)
            case .lost: .still(Self.settled) // it could be work as well, so only once you have clearly stopped
            }
        }
        carry("Break's over.", deadlines.next(for: game.label.name).map(deadlines.nudge) ?? "Back to \(focus.work?.place.name ?? "work").", patience: Self.fresh, when: when)
    }
    /// Later than this after a break, it is not about the break any more.
    static let fresh = 20.0, settled = 5.0
    /// From Settings: the real thing, only to the timer instead of to your work.
    func tryCarrying() {
        showPanel()
        carrier.show(.init(title: "All aboard the Pip Express!", reason: "Move the mouse and I let go.", look: .happy), from: panel.frame, takes: true, when: { .still(0.5) }, target: { [weak self] in self?.panel.frame }) {}
    }
    private var lastCaught = -1000.0
    /// A blocked site was opened. The page is gone already; with a timer running Pip takes you back as well.
    func caught(_ name: String) {
        // A break is yours. The site stays shut, and that is all.
        guard focus.on, model.running, !resting, focus.work != nil, carrier.step == .none, Focus.now - lastCaught > 15 else { return }
        lastCaught = Focus.now
        carry("Not \(name).", why(name), patience: 10) { [weak self] in if let self, model.running, !resting { .still(Carrier.pause) } else { .never } }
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
        if scrolling, model.open { return } // nothing to make longer or shorter
        // Scrolling can shorten a timer but never end it by accident.
        if scrolling, seconds < 0, model.remaining + seconds < 60 {
            guard model.remaining > 60 else { return }
            model.add(60 - model.remaining)
        } else { model.add(seconds) }
        sounds.play(scrolling ? (seconds > 0 ? .up : .down) : .tap)
    }

    func resetTimer() {
        dropPlan()
        let before = game.goalMet, built = bank(), worked = !resting
        game.onBreak = false
        aims.close(done: false, worked: model.worked)
        let home = standing
        model.reset(); standing = nil
        sayRecord(home) // after five more, or a round that was broken off
        if worked { tray.show(thoughts.waiting) }
        sounds.play(.pause)
        welcomeHome(built, before)
    }

    /// What was the longest or the most so far, when the last timer was up.
    private var record: String?
    /// The session that had its word, here or in Today. When it goes on and gets longer still, that is no news.
    private var told: Date? {
        get { (defaults.object(forKey: "saved.told") as? Double).map(Date.init(timeIntervalSince1970:)) }
        set { defaults.set(newValue?.timeIntervalSince1970, forKey: "saved.told") }
    }
    private func word(for home: Session?) -> String? { home.flatMap { s in told.map { abs($0.timeIntervalSince(s.at)) < 0.01 } == true ? nil : game.record(s) } }
    private func sayRecord(_ home: Session?) {
        guard let word = record else { return }
        told = home?.at; record = nil
        view.praise = word
    }
    func stopAlarm() {
        guard model.finished else { return }
        sounds.stopAlarm()
        // The first tap anywhere only quiets it, so the answer is never lost by accident.
        if aims.now != nil, view.ending == .done, !quieted { quieted = true; quietedAt = model.sinceEnd; return }
        quieted = false
        aims.close(done: false, worked: model.worked)
        let home = standing
        model.reset(); standing = nil
        sayRecord(home) // the longest one yet, said once the alarm is off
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
        tray.tuck()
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
        endHolding(keep: true) // you clicked somewhere else, and it is not lost
        dropOffer()
        if model.editing, model.hasTimer { model.editing = false }
        if !model.hasTimer { sayRecord(nil) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        openHome(takeFocus: true)
        return false
    }
}

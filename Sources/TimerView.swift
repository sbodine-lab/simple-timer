import AppKit

/// Draws the words. Only redraws when the words change, which is once a minute
/// while minutes are showing.
private final class TextLayerView: NSView {
    struct Item: Equatable { var text: String; var size: CGFloat; var center: CGPoint; var alpha: CGFloat }
    var item: Item? { didSet { if item != oldValue { needsDisplay = true } } }
    var ink = NSColor.white { didSet { if ink != oldValue { needsDisplay = true } } }
    /// A word at the top: paused, or waiting for you.
    var status = "" { didSet { if status != oldValue { needsDisplay = true } } }
    var sizeLabel: String? { didSet { if sizeLabel != oldValue { needsDisplay = true } } }
    /// One quiet line under the field: what the typed words mean.
    var noteIcon: String? { didSet { if noteIcon != oldValue { needsDisplay = true } } }
    var note = "" { didSet { if note != oldValue { needsDisplay = true } } }

    var noteMiddle: CGFloat = 0

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func setFrameSize(_ size: NSSize) { super.setFrameSize(size); needsDisplay = true }

    /// The words are drawn, so VoiceOver has to be told what they are.
    private var spoken: String { [item?.text ?? "", status, note].filter { !$0.isEmpty }.joined(separator: ", ") }
    override func isAccessibilityElement() -> Bool { !spoken.isEmpty }
    override func accessibilityRole() -> NSAccessibility.Role? { .staticText }
    override func accessibilityValue() -> Any? { spoken }

    static func size(of text: String, _ fontSize: CGFloat) -> NSSize {
        NSAttributedString(string: text, attributes: [.font: roundedFont(fontSize, .bold)]).size()
    }

    override func draw(_ dirtyRect: NSRect) {
        let w = bounds.width, h = bounds.height
        if let item {
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent((ink == .white ? 0.35 : 0) * item.alpha)
            shadow.shadowBlurRadius = 2
            shadow.shadowOffset = NSSize(width: 0, height: -1)
            let s = NSAttributedString(string: item.text, attributes: [
                .font: roundedFont(item.size, .bold), .shadow: shadow,
                .foregroundColor: ink.withAlphaComponent(item.alpha)])
            let size = s.size()
            s.draw(at: NSPoint(x: item.center.x - size.width / 2, y: item.center.y - size.height / 2))
        }
        if !note.isEmpty {
            func line(_ size: CGFloat) -> NSAttributedString {
                NSAttributedString(string: note, attributes: [.font: roundedFont(size, .semibold), .foregroundColor: ink.withAlphaComponent(0.75)])
            }
            let base = min(max(11, h * 0.12), 18), wide = line(base).size().width
            let s = line(wide > w - 34 ? max(7, base * (w - 34) / wide) : base), size = s.size()
            let icon: CGFloat = noteIcon == nil ? 0 : size.height + 3, x = (w - size.width - icon) / 2
            if let noteIcon { Icon.small(noteIcon).draw(in: NSRect(x: x, y: noteMiddle - size.height / 2, width: size.height, height: size.height), alpha: 1) }
            s.draw(at: NSPoint(x: x + icon, y: noteMiddle - size.height / 2))
        }
        if !status.isEmpty {
            let look: [NSAttributedString.Key: Any] = [.font: roundedFont(11, .semibold), .foregroundColor: ink.withAlphaComponent(0.85)]
            var s = NSAttributedString(string: status, attributes: look), short = status
            while s.size().width > w - 32, short.count > 4 { // the start of a long one says enough
                short = String(short.dropLast()).trimmingCharacters(in: .whitespaces)
                s = NSAttributedString(string: short + "…", attributes: look)
            }
            s.draw(at: NSPoint(x: (w - s.size().width) / 2, y: h - 5 - s.size().height))
        }
        if let sizeLabel {
            let s = NSAttributedString(string: sizeLabel, attributes: [
                .font: roundedFont(10, .semibold), .foregroundColor: NSColor.white])
            let size = s.size()
            let pill = NSRect(x: (w - size.width) / 2 - 6, y: h - 4 - size.height - 4,
                              width: size.width + 12, height: size.height + 4)
            NSColor.black.withAlphaComponent(0.55).setFill()
            NSBezierPath(roundedRect: pill, xRadius: pill.height / 2, yRadius: pill.height / 2).fill()
            s.draw(at: NSPoint(x: pill.minX + 6, y: pill.minY + 2))
        }
    }
}

struct Edges: OptionSet {
    let rawValue: Int
    static let left = Edges(rawValue: 1), right = Edges(rawValue: 2)
    static let top = Edges(rawValue: 4), bottom = Edges(rawValue: 8)
}

/// Something Pip asks, in place of the time. The first answer is the main one.
struct Ask: Equatable {
    var text: String, yes = "Yes", no = "No", yesTip = "", noTip = "", mood = Mood.wow
    static func place(_ name: String) -> Ask { Ask(text: name + " for work?", yesTip: "Allow for today", noTip: "Bring my work to the front", mood: .doubt) }
    static let done = Ask(text: "Did you finish?", yes: "Did it", no: "Not yet", yesTip: "Mark this goal as finished", noTip: "See what to do next", mood: .happy)
    static func moveOn(_ minutes: Int) -> Ask { Ask(text: "Time to move on?", yes: "Move on", no: "\(minutes) more", yesTip: "Let it go for now", noTip: "Keep at it for \(minutes) minutes", mood: .wow) }
}

/// What the view asks the app to do.
protocol TimerViewDelegate: AnyObject {
    func submit(_ text: String)
    func startTimer(_ seconds: Double)
    func cancelInput()
    func focusInput()
    func togglePause()
    func addTime(_ seconds: Double, scrolling: Bool)
    func resetTimer()
    func stopAlarm()
    func startAgain()
    func answer(_ work: Bool)
    /// One of the two buttons once the time is up.
    func ended(_ first: Bool)
    func reached()
    /// Enough, for one that counts up.
    func stopped()
    func makeRoom(_ needed: Bool)
    func describe(_ typed: String) -> String
    func stepped(up: Bool)
    func windowMoved()
    func windowResized()
    func resize(edges: Edges, from start: NSRect, by delta: NSSize, keepShape: Bool)
    func scale(by factor: CGFloat)
}

extension TimerViewDelegate {
    func ended(_ first: Bool) { if first { stopAlarm() } else { startAgain() } }
    func reached() { resetTimer() }
    func stopped() { resetTimer() }
    func makeRoom(_ needed: Bool) {}
}

final class TimerView: NSView, NSTextFieldDelegate {
    let model: TimerModel
    weak var delegate: TimerViewDelegate?
    var theme: Theme { didSet { applyTheme() } }
    /// True while an edge is dragged and briefly after a size change.
    var showsSize = false { didSet { if showsSize != oldValue { refresh() } } }

    /// The welcome shows typing without the quick times.
    var showsChips = true

    /// Pip walks along the bottom as time passes. Nil keeps the timer to just the time.
    var wearing: [String]? { didSet { pip.wearing = wearing ?? []; refresh() } }
    /// A place to ask about, in place of the time.
    var question: String? { didSet { ask = question.map(Ask.place) } }
    var ask: Ask? { didSet { if ask != oldValue { refresh() } } }
    /// What to ask when the time is up. Nil is a plain "Time's up".
    var ending: Ask? { didSet { if ending != oldValue { refresh() } } }
    /// The thing to finish, in small words above the time.
    var aim: String? { didSet { if aim != oldValue { refresh() } } }
    /// After real work the second button is a break. After a break, or a short timer, it is the same again.
    var rests = false
    /// A quiet word after finishing something, until the next timer.
    var praise: String? { didSet { if praise != oldValue { fieldLayout = nil; refresh() } } }

    /// A line for something that came to mind, in place of whatever is shown. What runs underneath runs on.
    var holding = false {
        didSet {
            guard holding != oldValue else { return }
            field.setAccessibilityLabel(holding ? "Thought" : "Time")
            fieldLayout = nil
            refresh()
        }
    }
    /// Yesterday's goal, shown pale where you type, with a word on where it comes from. Return takes it, like any pale time.
    var offer: (text: String, note: String)? { didSet { if offer?.text != oldValue?.text { fieldLayout = nil; refresh() } } }

    /// The label found in what is being typed.
    var noteIcon: String? { get { words.noteIcon } set { words.noteIcon = newValue } }

    let field = NSTextField()
    private let background = BackgroundView()
    private let words = TextLayerView()
    private var controls: ControlRow!
    private var pauseButton: CapsuleButton!
    private var chips: [CapsuleButton] = []
    private var stopButton: CapsuleButton!
    private var againButton: CapsuleButton!
    private var yesButton: CapsuleButton!
    private var noButton: CapsuleButton!
    private let pip = PipView(.work, [])
    /// What the session that just ended has built. It comes down next to the words.
    /// How Pip takes it when the time is up.
    var finishing = Finish.hop
    var built: String? { didSet { if built != oldValue { refresh() } } }
    private let home = NSImageView()
    // What it shows right now, for the checks.
    var shownText: String { words.item?.text ?? "" }
    var shownControls: [String] { let was = hovering; hovering = true; defer { hovering = was }; return controls.buttons.filter { !$0.isHidden }.map(\.face) }
    var shownNote: (over: String, under: String) { (words.status, words.note) }
    var wayOn: String { againButton.isHidden ? "" : againButton.face }

    /// Someone is pointing at it, so nothing on it should change under their hand.
    var pointed: Bool { hovering || holding }
    private var hovering = false { didSet { if hovering != oldValue { refresh() } } }

    init(model: TimerModel, theme: Theme, frame: NSRect) {
        self.model = model
        self.theme = theme
        super.init(frame: frame)
        wantsLayer = true
        for v in [background, words] as [NSView] {
            v.frame = bounds
            v.autoresizingMask = [.width, .height]
            addSubview(v)
        }

        pip.isHidden = true
        addSubview(pip)
        home.isHidden = true
        home.wantsLayer = true
        home.imageScaling = .scaleProportionallyUpOrDown
        home.setAccessibilityElement(false)
        addSubview(home)
        yesButton = CapsuleButton(text: "Yes", tip: "Allow for today") { [weak self] in self?.delegate?.answer(true) }
        noButton = CapsuleButton(text: "No", tip: "Bring my work to the front") { [weak self] in self?.delegate?.answer(false) }
        addSubview(yesButton)
        addSubview(noButton)
        pauseButton = CapsuleButton(symbol: "pause.fill", tip: "Pause (⌃⌥P)") { [weak self] in self?.delegate?.togglePause() }
        // Three things, only while you point at it. Clicking the timer pauses it, scrolling changes the time,
        // and everything else is in the right-click menu.
        controls = ControlRow([
            pauseButton,
            CapsuleButton(text: "+5", tip: "Add 5 minutes") { [weak self] in self?.delegate?.addTime(300, scrolling: false) },
            CapsuleButton(symbol: "xmark", tip: "End this timer") { [weak self] in guard let self else { return }; if aim != nil { delegate?.reached() } else if model.open { delegate?.stopped() } else { delegate?.resetTimer() } },
        ])
        controls.dropOrder = [controls.buttons[1]]
        addSubview(controls)

        makeChips()
        stopButton = CapsuleButton(text: "Done", tip: "Stop the alarm (click anywhere, Esc, or ⌃⌥P)") {
            [weak self] in self?.delegate?.ended(true)
        }
        againButton = CapsuleButton(text: "Again", tip: "Start the same timer again") { [weak self] in self?.delegate?.ended(false) }
        addSubview(stopButton)
        addSubview(againButton)

        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.alignment = .center
        field.textColor = .white
        field.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.delegate = self
        field.setAccessibilityLabel("Time")
        addSubview(field)

        applyTheme()
    }
    required init?(coder: NSCoder) { fatalError() }

    /// Rebuilds the quick time buttons after they change in Settings.
    func makeChips() {
        chips.forEach { $0.removeFromSuperview() }
        chips = presetMinutes.map { m in
            CapsuleButton(text: "\(m)", tip: "Start \(m) minutes") { [weak self] in self?.delegate?.startTimer(Double(m) * 60) }
        }
        chips.forEach(addSubview)
        fieldLayout = nil
        if field.superview != nil { refresh() }
    }

    // MARK: Showing the state

    private func applyTheme() {
        fieldLayout = nil
        // Only its own window: the examples in the welcome and settings must not darken theirs.
        if window?.contentView === self { window?.appearance = NSAppearance(named: theme.isLight ? .aqua : .darkAqua) }
        refresh()
        window?.invalidateShadow()
    }

    private var timeSize: (_ characters: Int, _ small: Bool) -> CGFloat {
        let w = bounds.width, h = bounds.height
        return { max(10, min(h * ($1 ? 0.48 : 0.66), w * 0.86 / (CGFloat(max($0, 4)) * 0.6))) }
    }

    /// Puts everything where the current state says it goes. Cheap enough to call on every change.
    func refresh() {
        let w = bounds.width, h = bounds.height, phase = holding ? .input : model.phase
        let middle = CGPoint(x: w / 2, y: h / 2)
        background.update(theme: theme, model: model, alarmHovered: hovering)
        let ink = theme.ink(finished: model.rings)
        words.ink = ink
        controls.tint(ink)
        for b in chips + [againButton, noButton] { b?.ink = ink }

        let asks = phase == .timer && ask != nil && h >= 50 && w >= 140
        let showControls = phase == .timer && hovering && !asks && !showsSize && h >= 50
        setHidden(controls, !showControls)
        setHidden(field, phase != .input)
        words.sizeLabel = showsSize ? "\(Int(w)) × \(Int(h))" : nil
        words.status = phase == .timer && !model.running && !showControls && !asks && !showsSize && h >= 60 ? model.held ? "Waiting for you" : "Paused" : ""
        if holding, h >= 60 { words.status = model.finished ? model.rings ? "Time's up" : "" : model.hasTimer ? model.displayText : "" }
        if words.status.isEmpty, phase == .timer, !showControls, !asks, !showsSize, h >= 60, let aim { words.status = aim }
        switch phase {
        case .timer where asks:
            let a = ask!
            yesButton.set(text: a.yes, tip: a.yesTip); noButton.set(text: a.no, tip: a.noTip)
            layoutPair(a.text, yesButton, noButton, a.mood)
        case .timer:
            let text = model.displayText
            var size = timeSize(text.count, false), center = middle
            if showControls {
                let done = aim != nil || model.open
                controls.buttons[2].set(symbol: done ? "checkmark" : "xmark", tip: aim != nil ? "Did it" : model.open ? "That's it" : "End this timer")
                size *= h >= 90 ? 0.76 : 0.6
                controls.buttons.forEach { $0.roomy = h >= 90 }
                center.y += (h >= 90 ? 0.14 : 0.18) * h
                controls.arrange(within: w - 8, without: model.open ? controls.buttons[1] : nil)
                controls.setFrameOrigin(NSPoint(x: ((w - controls.frame.width) / 2).rounded(), y: max(4, 0.07 * h).rounded()))
                pauseButton.set(symbol: model.running ? "pause.fill" : "play.fill",
                                tip: model.running ? "Pause (⌃⌥P)" : "Resume (⌃⌥P)")
            }
            words.item = .init(text: text, size: size, center: center, alpha: model.running ? 1 : 0.6)
        case .finished:
            // Stopped by hand it says what that came to, because nobody has to be told that the time is up.
            let e = ending ?? Ask(text: model.calm ? spoken(max(1, (model.worked / 60).rounded()) * 60) : "Time's up", yes: "Done", no: rests ? "Break" : "Again", yesTip: model.calm ? "Click anywhere, Esc, or ⌃⌥P" : "Stop the alarm (click anywhere, Esc, or ⌃⌥P)",
                                  noTip: rests ? "Rest for \(shortDuration(Game.rest))" : "Start \(shortDuration(model.lastDuration)) again", mood: .cheer)
            stopButton.set(text: e.yes, tip: e.yesTip); againButton.set(text: e.no, tip: e.noTip)
            layoutPair(e.text, stopButton, againButton, e.mood)
        case .input:
            words.item = nil
        }
        if phase != .finished { setHidden(home, true); setHidden(stopButton, true); setHidden(againButton, true) }
        if !asks { setHidden(yesButton, true); setHidden(noButton, true) }
        if phase == .timer, !asks { walk(!showControls && !showsSize) } else if phase == .input { setHidden(pip, true) }
        layoutInput(visible: phase == .input)
        delegate?.makeRoom(holding || phase == .timer && ask != nil || phase == .finished && ending != nil)
    }

    private func setHidden(_ v: NSView, _ hidden: Bool) { if v.isHidden != hidden { v.isHidden = hidden } }

    /// Pip peeks over the bottom edge, right where the time has got to.
    private func walk(_ shown: Bool) {
        let w = bounds.width, h = bounds.height
        guard shown, wearing != nil, h >= 70, w >= 150 else { setHidden(pip, true); return }
        pip.rim = false
        // Heads down like you, until the last minute is worth watching.
        pip.mood = model.held ? .wait : !model.running ? .rest : !model.open && model.remaining <= 60 && model.lastDuration > 60 ? .wow : .work
        let side = (h * 0.36).rounded(), inset = BackgroundView.cornerRadius(h) * 0.5
        let x = min(max(w * model.fraction - side / 2, inset), w - side - inset).rounded()
        // Just high enough to see over the edge, so the number keeps the space.
        let r = NSRect(x: x, y: -(side * 0.15).rounded(), width: side, height: (side * PipView.shape).rounded())
        if pip.frame != r { pip.frame = r }
        setHidden(pip, false)
    }

    /// A few words with Pip beside them, and two buttons underneath. The first one is the main one.
    private func layoutPair(_ text: String, _ first: CapsuleButton, _ second: CapsuleButton, _ mood: Mood) {
        let w = bounds.width, h = bounds.height
        if h >= 50, w >= 140 {
            let friend = wearing != nil && h >= 70 && w >= 150, new = h >= 70 && w >= 200 && model.finished ? built : nil
            let size = min(timeSize(text.count + (friend ? 4 : 0) + (new == nil ? 0 : 4), true), h * 0.36)
            let textSize = TextLayerView.size(of: text, size), textHeight = textSize.height
            let side = friend ? max(size * 2, h * 0.48) : 0, dot = side * PipView.dot, company = friend && (wearing ?? []).contains { Gift.of($0)?.spot == .side }, space = friend ? size * 0.35 + (company ? side * 0.1 : 0) : 0
            let lot = new == nil ? 0 : h * 0.42, beside = new == nil ? 0 : size * 0.3 // the building and the air next to it
            first.layout(.stop(min(max(0.13 * h, h < 70 ? 11 : 12), 22)))
            let rowHeight = max(first.frame.height, second.frame.height), gap = 0.06 * h
            let bottom = (h - max(textHeight, dot) - gap - rowHeight) / 2, middle = bottom + rowHeight + gap + max(textHeight, dot) / 2
            words.item = .init(text: text, size: size, center: CGPoint(x: (w + dot + space - lot - beside) / 2, y: middle), alpha: 1)
            if friend {
                pip.mood = mood
                pip.rim = true
                let was = pip.isHidden || pip.frame.minY < 0
                pip.frame = NSRect(x: ((w - textSize.width - dot - space - lot - beside - (side - dot)) / 2).rounded(), y: (middle - side * PipView.middle).rounded(), width: side, height: side * PipView.shape)
                setHidden(pip, false)
                if was { pip.finish(mood == .cheer ? finishing : .hop) }
            } else { setHidden(pip, true) }
            if let new {
                let r = NSRect(x: ((w + textSize.width + dot + space + beside - lot) / 2).rounded(), y: (middle - lot * 0.5).rounded(), width: lot, height: lot)
                if home.frame != r || home.image == nil || home.isHidden { home.frame = r; home.image = Icon.at(lot, new) }
                if home.isHidden { setHidden(home, false); comeDown() }
            } else { setHidden(home, true) }
            let x = (w - first.frame.width - 8 - second.frame.width) / 2
            place(first, x, bottom + rowHeight / 2)
            place(second, x + first.frame.width + 8, bottom + rowHeight / 2)
            setHidden(second, false)
        } else {
            setHidden(pip, true); setHidden(home, true)
            let size = max(10, min(0.42 * h, 0.86 * w / 10.2)), textWidth = TextLayerView.size(of: text, size).width
            first.layout(.stop(0.8 * size))
            let x = (w - textWidth - 0.5 * size - first.frame.width) / 2
            words.item = .init(text: text, size: size, center: CGPoint(x: x + textWidth / 2, y: h / 2), alpha: 1)
            place(first, x + textWidth + 0.5 * size, h / 2)
            setHidden(second, true)
        }
        setHidden(first, false)
    }

    /// Set down from above, with a little weight.
    private func comeDown() {
        guard Feel.on, let layer = home.layer else { return }
        let a = CASpringAnimation(keyPath: "transform.translation.y"), b = CABasicAnimation(keyPath: "opacity")
        a.fromValue = bounds.height * 0.5; a.toValue = 0; a.stiffness = 260; a.damping = 19; a.duration = min(a.settlingDuration, 1)
        b.fromValue = 0; b.toValue = 1; b.duration = 0.12
        for x in [a, b] { x.beginTime = CACurrentMediaTime() + 0.25; x.fillMode = .backwards; layer.add(x, forKey: x.keyPath) }
    }

    private func place(_ v: NSView, _ x: CGFloat, _ middleY: CGFloat) {
        v.setFrameOrigin(NSPoint(x: x.rounded(), y: (middleY - v.frame.height / 2).rounded()))
    }

    private var fieldLayout: (size: NSSize, last: Double, typed: String, chips: Bool, offer: String?)?

    private func layoutInput(visible: Bool) {
        let w = bounds.width, h = bounds.height
        // As many quick times as fit, in order.
        var fitting: [CapsuleButton] = [], chipsWidth: CGFloat = -4
        for chip in chips where chipsWidth + 4 + chip.frame.width <= w - 12 {
            fitting.append(chip)
            chipsWidth += 4 + chip.frame.width
        }
        let typed = visible ? field.stringValue : ""
        if !visible || h < 70 { words.note = "" }
        // At rest it is only the last time, waiting. Quick times appear when you point at it or start to type.
        // Yesterday's goal is only there while you are typing, and for that moment it has the row to itself.
        let offered = !holding && typed.isEmpty && field.currentEditor() != nil ? offer : nil
        let showChips = visible && showsChips && !holding && offered == nil && h >= 70 && !fitting.isEmpty && typed.isEmpty && (hovering || field.currentEditor() != nil)
        for chip in chips { setHidden(chip, !(showChips && fitting.contains(chip))) }
        guard visible, fieldLayout?.size != bounds.size || fieldLayout?.offer != offered?.text || fieldLayout?.last != model.lastDuration || fieldLayout?.typed != typed || fieldLayout?.chips != showChips else { return }
        fieldLayout = (bounds.size, model.lastDuration, typed, showChips, offered?.text)

        // Long phrases shrink to stay in view.
        var size = timeSize(6, h >= 70)
        let pale = holding ? "Hold a thought" : offered?.text
        if let pale, typed.isEmpty { size = max(min(size, 13), min(size, size * (w - 34) / TextLayerView.size(of: pale, size).width)) }
        // A thought starts at the size of the words it takes the place of, so it does not jump.
        if holding, !typed.isEmpty { size = min(size, size * (w - 34) / TextLayerView.size(of: pale!, size).width) }
        // Past that it scrolls. A thought is a whole sentence, so it stays as large as the line under it.
        if !typed.isEmpty { size = max(min(size, holding ? max(13, min(h * 0.14, 20)) : 13), min(size, size * (w - 34) / TextLayerView.size(of: typed, size).width)) }
        let font = roundedFont(size, .bold)
        let minutes = model.lastDuration / 60
        let hint = pale ?? (minutes >= 1 && minutes == minutes.rounded() ? "\(Int(minutes)) min" : "25 min")
        let centered = NSMutableParagraphStyle()
        centered.alignment = .center
        centered.lineBreakMode = .byTruncatingTail
        if field.font != font {
            field.font = font
            if let editor = field.currentEditor() as? NSTextView { editor.font = font; editor.typingAttributes[.font] = font }
        }
        field.textColor = theme.ink(finished: false)
        field.placeholderAttributedString = NSAttributedString(string: hint, attributes: [
            .font: font, .foregroundColor: theme.ink(finished: false).withAlphaComponent(pale == nil ? 0.35 : 0.5), .paragraphStyle: centered])
        let fieldHeight = ceil(field.cell!.cellSize.height), chipHeight = chips.first?.frame.height ?? 0
        // The row under the field holds either the quick times or what was understood.
        let thanks = holding ? (model.hasTimer && !model.finished ? "You get it back at the end" : "It waits in the menu") : offered?.note ?? (typed.isEmpty && !showChips ? praise : nil)
        let row = h >= 70 && (showChips || !typed.isEmpty || thanks != nil)
        let stack = row ? fieldHeight + 4 + chipHeight : fieldHeight
        let bottom = (h - stack) / 2
        if h >= 70 {
            words.note = thanks ?? delegate?.describe(typed) ?? ""
            if thanks != nil { words.noteIcon = nil }
            words.noteMiddle = max(bottom, 5) + chipHeight / 2
        }
        let side: CGFloat = holding ? max(10, min(14, h * 0.12)) : 10 // a long one scrolls, and not under the round corner
        field.frame = NSRect(x: side, y: (bottom + stack - fieldHeight).rounded(), width: w - side * 2, height: fieldHeight)
        var x = (w - chipsWidth) / 2
        for chip in fitting {
            place(chip, x, max(bottom, 5) + chipHeight / 2)
            x += chip.frame.width + 4
        }
    }

    override func setFrameSize(_ size: NSSize) {
        super.setFrameSize(size)
        if controls != nil, field.superview != nil { refresh() }
    }

    // MARK: Typing

    func controlTextDidChange(_ note: Notification) { refresh() }
    func controlTextDidEndEditing(_ note: Notification) { DispatchQueue.main.async { [weak self] in self?.refresh() } }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        switch command {
        case #selector(insertNewline(_:)): delegate?.submit(field.stringValue)
        case #selector(cancelOperation(_:)): delegate?.cancelInput()
        case #selector(moveUp(_:)) where holding, #selector(moveDown(_:)) where holding: return false
        case #selector(moveUp(_:)): step(1)
        case #selector(moveDown(_:)): step(-1)
        default: return false
        }
        return true
    }

    private func step(_ direction: Int) {
        let now = Int((parseDuration(field.stringValue) ?? 0) / 60)
        let next = min(max(now + direction, 0), 999)
        field.stringValue = next == 0 ? "" : "\(next)"
        refresh()
        field.currentEditor()?.selectedRange = NSRange(location: field.stringValue.count, length: 0)
        delegate?.stepped(up: direction > 0)
    }

    // MARK: Mouse

    private enum Drag { case move(NSRect, NSPoint), resize(Edges, NSRect, NSPoint) }
    private var drag: Drag?
    private var dragged = false

    override var isOpaque: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways], owner: self))
    }
    override func mouseEntered(with event: NSEvent) { hovering = true }
    override func mouseExited(with event: NSEvent) { hovering = false; NSCursor.arrow.set() }
    override func mouseMoved(with event: NSEvent) {
        hovering = true
        updateCursor(edges(at: convert(event.locationInWindow, from: nil)))
    }

    func edges(at p: NSPoint) -> Edges {
        guard bounds.contains(p) else { return [] }
        func pick(_ reach: CGFloat) -> Edges {
            var e: Edges = []
            if p.x < reach { e.insert(.left) } else if p.x > bounds.width - reach { e.insert(.right) }
            if p.y < reach { e.insert(.bottom) } else if p.y > bounds.height - reach { e.insert(.top) }
            return e
        }
        let corner = pick(min(16, bounds.height / 3))
        let isCorner = !corner.isDisjoint(with: [.left, .right]) && !corner.isDisjoint(with: [.top, .bottom])
        return isCorner ? corner : pick(min(7, bounds.height / 6))
    }

    private func updateCursor(_ e: Edges) {
        guard !e.isEmpty else {
            if !field.isHidden, field.frame.contains(convert(window?.mouseLocationOutsideOfEventStream ?? .zero, from: nil)) { return }
            NSCursor.arrow.set()
            return
        }
        guard #available(macOS 15, *) else {
            (e.isSubset(of: [.left, .right]) ? NSCursor.resizeLeftRight : .resizeUpDown).set()
            return
        }
        let position: NSCursor.FrameResizePosition = switch e {
        case [.left, .top]: .topLeft
        case [.right, .top]: .topRight
        case [.left, .bottom]: .bottomLeft
        case [.right, .bottom]: .bottomRight
        case .left: .left
        case .right: .right
        case .top: .top
        default: .bottom
        }
        NSCursor.frameResize(position: position, directions: .all).set()
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let p = superview.map { convert(point, from: $0) } ?? point
        guard bounds.contains(p) else { return nil }
        // Edges resize even where a button or the text field reaches them.
        if !model.finished || holding, !edges(at: p).isEmpty { return self }
        let hit = super.hitTest(point) ?? self
        return hit is CapsuleButton ? hit : nearbyButton(p) ?? hit
    }

    /// The buttons are small, so a click that lands just beside one still counts.
    private func nearbyButton(_ p: NSPoint) -> CapsuleButton? {
        (controls.buttons + chips + [stopButton, againButton, yesButton, noButton]).compactMap { $0 }
            .filter { !$0.isHiddenOrHasHiddenAncestor }
            .map { b -> (CapsuleButton, CGFloat) in
                let r = b.convert(b.bounds, to: self)
                return (b, hypot(max(r.minX - p.x, 0, p.x - r.maxX), max(r.minY - p.y, 0, p.y - r.maxY)))
            }
            .filter { $0.1 <= 5 }.min { $0.1 < $1.1 }?.0
    }

    /// The time goes down a little with your finger, and comes back when you let go or start to drag.
    private(set) var pressed = false {
        didSet {
            guard pressed != oldValue else { return }
            background.pressed = pressed
            if pressed { tick() }
            words.spring(to: pressed ? CATransform3DMakeTranslation(0, -1.5, 0) : CATransform3DIdentity, stiffness: pressed ? 2600 : 620, damping: pressed ? 90 : 17)
        }
    }

    override func mouseDown(with event: NSEvent) {
        if model.finished, !holding { drag = nil; delegate?.stopAlarm(); return }
        guard let window else { return }
        let e = edges(at: convert(event.locationInWindow, from: nil))
        drag = e.isEmpty ? .move(window.frame, NSEvent.mouseLocation) : .resize(e, window.frame, NSEvent.mouseLocation)
        dragged = false
        if e.isEmpty, model.phase == .timer, !holding { pressed = true }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let window, let drag else { return }
        let now = NSEvent.mouseLocation
        switch drag {
        case .move(let start, let from):
            guard dragged || hypot(now.x - from.x, now.y - from.y) >= 3 else { return }
            if !dragged { pressed = false; Touch.feel(.lift) }
            dragged = true
            window.setFrameOrigin(NSPoint(x: start.minX + now.x - from.x, y: start.minY + now.y - from.y))
        case .resize(let e, let start, let from):
            dragged = true
            showsSize = true
            delegate?.resize(edges: e, from: start, by: NSSize(width: now.x - from.x, height: now.y - from.y),
                             keepShape: event.modifierFlags.contains(.shift))
        }
    }

    override func mouseUp(with event: NSEvent) {
        defer { drag = nil; pressed = false }
        switch drag {
        case .move:
            if dragged { delegate?.windowMoved() }
            else if holding { break } // typing goes on
            else if model.phase == .timer { delegate?.togglePause() }
            else if model.phase == .input, field.currentEditor() == nil { delegate?.focusInput() }
        case .resize: showsSize = false; if dragged { delegate?.windowResized() }
        case nil: break
        }
    }

    // MARK: Scroll and pinch

    private var scrolled: CGFloat = 0

    override func scrollWheel(with event: NSEvent) {
        if event.phase.contains(.ended) || event.phase.contains(.cancelled) { scrolled = 0 }
        guard event.momentumPhase.isEmpty else { return }
        let dy = event.scrollingDeltaY
        if !event.modifierFlags.isDisjoint(with: [.command, .option]) {
            delegate?.scale(by: 1 + dy * (event.hasPreciseScrollingDeltas ? 0.008 : 0.06))
            return
        }
        guard !model.finished, !holding else { return }
        scrolled += event.hasPreciseScrollingDeltas ? dy / 40 : dy
        let steps = Int(scrolled)
        guard steps != 0 else { return }
        scrolled -= CGFloat(steps)
        Touch.feel(.notch) // each minute is a notch you can feel
        for _ in 0..<min(abs(steps), 3) {
            if model.phase == .input { step(steps.signum()) } else { delegate?.addTime(Double(steps.signum()) * 60, scrolling: true) }
        }
    }

    override func magnify(with event: NSEvent) { delegate?.scale(by: 1 + event.magnification) }
}

import AppKit

/// The timer to practice on in the welcome. It understands the same words as the real one, but nothing is saved.
final class Demo: TimerViewDelegate {
    let model = TimerModel.demo()
    let view: TimerView
    var onStart: () -> Void = {}
    private let app: AppDelegate
    private var width: NSLayoutConstraint!, height: NSLayoutConstraint!

    init(app: AppDelegate) {
        self.app = app
        view = TimerView(model: model, theme: app.view.theme, frame: NSRect(x: 0, y: 0, width: 330, height: 132))
        width = view.widthAnchor.constraint(equalToConstant: 330)
        height = view.heightAnchor.constraint(equalToConstant: 132)
        view.delegate = self
        model.onChange = { [weak self] in self?.view.refresh() }
        // In case it is over before it could be sped up.
        model.onFinish = { [weak self] in self?.view.refresh(); self?.hurry() }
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
    private var rushing: Timer?, done: () -> Void = {}
    /// Lets the minutes fly by, then says so. Whatever you press on the way gets it there at once.
    func rush(_ done: @escaping () -> Void) {
        self.done = done
        rushing?.invalidate()
        let step = model.remaining / 44
        var n = -14 // a moment to see it start
        let t = Timer(timeInterval: 1 / 30, repeats: true) { [weak self] _ in
            guard let self else { return }
            // Closed in the middle: it is there to try again next time.
            guard view.window?.isVisible == true else { return stop() }
            n += 1
            guard n > 0 else { return }
            if n >= 44 { return hurry() }
            model.add(-step)
            if n % 6 == 0 { app.sounds.play(.up) }
        }
        RunLoop.main.add(t, forMode: .common)
        rushing = t
    }
    private func hurry() {
        guard rushing != nil else { return }
        stop()
        done()
    }
    func stop() { rushing?.invalidate(); rushing = nil; model.reset() }

    func submit(_ text: String) {
        if text.trimmingCharacters(in: .whitespaces).isEmpty { return begin(1500, false) } // Return on the pale time takes it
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
    func focusInput() { app.sounds.play(.tap); view.window?.makeFirstResponder(view.field); view.refresh() }
    func cancelInput() { view.field.stringValue = ""; view.window?.makeFirstResponder(nil) }
    func togglePause() { hurry() }
    func resetTimer() { hurry() }
    func stopAlarm() { hurry() }
    func startAgain() { hurry() }
    func answer(_ work: Bool) {}
    func addTime(_ seconds: Double, scrolling: Bool) { if !scrolling { hurry() } }
    func stepped(up: Bool) { app.sounds.play(up ? .up : .down) }
    func released() { app.sounds.play(.release) }
    // The example stays where it is.
    func windowMoved() {}
    func windowResized() {}
    func resize(edges: Edges, from start: NSRect, by delta: NSSize, keepShape: Bool) {}
    func scale(by factor: CGFloat) {}
}

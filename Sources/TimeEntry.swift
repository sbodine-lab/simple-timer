import AppKit

/// Type any time and press Return. Says what it understood underneath.
final class TimeEntry: NSView, NSTextFieldDelegate {
    let field = NSTextField()
    var onType: (String) -> Void = { _ in }, onStart: () -> Void = {}, onCancel: () -> Void = {}
    private let app: AppDelegate, usual: Double
    /// Yesterday's goal, pale in the field until you type. Return or Start takes it.
    private let offer: Aims.Record?
    private let note = NSTextField(labelWithString: "")

    init(app: AppDelegate, typed: String, usual: Double) {
        self.app = app; self.usual = usual
        offer = app.game.onBreak ? nil : app.offer()
        super.init(frame: .zero)
        field.stringValue = typed
        field.placeholderString = offer?.text ?? spoken(usual)
        field.font = roundedFont(19, .semibold)
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.delegate = self
        field.setAccessibilityLabel("Time")
        field.toolTip = "A time, or something to finish, like “25 outline the essay”"
        note.font = .systemFont(ofSize: 12)
        note.textColor = .secondaryLabelColor
        note.alignment = .center
        let go = BubbleButton("Start") { [weak self] in self?.submit() }
        for v in [field, go, note] { v.translatesAutoresizingMaskIntoConstraints = false; addSubview(v) }
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 320), heightAnchor.constraint(equalToConstant: 74),
            go.topAnchor.constraint(equalTo: topAnchor, constant: 4), go.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            field.centerYAnchor.constraint(equalTo: go.centerYAnchor), field.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 22),
            field.trailingAnchor.constraint(equalTo: go.leadingAnchor, constant: -8),
            note.bottomAnchor.constraint(equalTo: bottomAnchor), note.leadingAnchor.constraint(equalTo: leadingAnchor), note.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
        explain()
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        Touch.well(NSRect(x: 0, y: bounds.height - 52, width: bounds.width, height: 52), radius: 26, dark: Touch.dark(effectiveAppearance))
    }
    private func explain() {
        let words = app.explain(field.stringValue).0
        note.stringValue = words
        if let offer, field.stringValue.isEmpty { note.stringValue = "Pick up yesterday’s goal? \(spoken(app.length(of: offer)))" }
        // Knowing your own pace is half of not getting stuck.
        if let (time, _) = splitAim(field.stringValue, app.game), let r = understand(time), let more = app.aims.likely(r.seconds) {
            note.stringValue = "Similar goals took about \(spoken(more))"
        }
    }
    func submit() {
        let text = field.stringValue
        if text.trimmingCharacters(in: .whitespaces).isEmpty {
            guard let offer else { onStart(); return app.startTimer(usual) }
            onStart()
            app.startTimer(app.length(of: offer), remember: false, aim: offer.text)
        }
        else if app.explains(text) { onStart(); app.begin(text) }
        else { app.sounds.play(.reject); field.currentEditor()?.selectAll(nil) }
    }
    func controlTextDidChange(_ note: Notification) { onType(field.stringValue); explain() }
    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        switch command {
        case #selector(insertNewline(_:)): submit()
        case #selector(cancelOperation(_:)): onCancel()
        default: return false
        }
        return true
    }
}

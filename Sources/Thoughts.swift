import AppKit

/// What came to mind while you were doing something else. Said once, it can leave your head: Pip holds it and gives it
/// back when the session ends. After that it is in the menu until you clear it. It never leaves this Mac.
final class Thoughts {
    struct Thought: Equatable { var at: Date, text: String, handed = false }
    /// Longer than this is not a thought any more, and more than this nobody reads.
    static let long = 200, most = 60

    private let defaults: UserDefaults
    private(set) var all: [Thought] = []
    var now: () -> Date = { Date() }

    init(defaults: UserDefaults) { self.defaults = defaults; load() }
    func load() {
        all = (defaults.array(forKey: "thoughts") as? [[String: Any]] ?? []).compactMap {
            guard let at = $0["at"] as? Double, let text = $0["text"] as? String else { return nil }
            return Thought(at: Date(timeIntervalSince1970: at), text: text, handed: $0["handed"] as? Bool ?? false)
        }
    }
    private func save() {
        if all.isEmpty { return defaults.removeObject(forKey: "thoughts") }
        defaults.set(all.map { ["at": $0.at.timeIntervalSince1970, "text": $0.text, "handed": $0.handed] as [String: Any] }, forKey: "thoughts")
    }

    @discardableResult
    func hold(_ typed: String) -> Bool {
        let t = typed.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard !t.isEmpty else { return false }
        // Whole seconds come back from the disk exactly as they went.
        all.append(Thought(at: Date(timeIntervalSince1970: now().timeIntervalSince1970.rounded(.down)), text: t.prefix(1).uppercased() + String(t.dropFirst().prefix(Self.long - 1))))
        // Only ever one that you have seen makes room.
        if all.count > Self.most, let old = all.firstIndex(where: \.handed) { all.remove(at: old) }
        save()
        return true
    }
    /// Another day's list was read, and these are not to be lost over it.
    func keep(_ some: [Thought]) { let new = some.filter { !all.contains($0) }; if !new.isEmpty { all += new; save() } }
    /// The ones you have not been given back yet.
    var waiting: [Thought] { all.filter { !$0.handed } }
    func handed(_ some: [Thought]) {
        guard !some.isEmpty else { return }
        for i in all.indices where some.contains(where: { $0.at == all[i].at && $0.text == all[i].text }) { all[i].handed = true }
        save()
    }
    func clear(_ t: Thought) { all.removeAll { $0.at == t.at && $0.text == t.text }; save() }
    func clearAll() { all = []; save() }
}

/// The short list that hangs under the timer when a session ends. It never takes the keyboard, and goes when the next one starts.
final class Tray {
    static let rows = 4
    /// The pictures are taken behind everything you have open.
    static var level = NSWindow.Level.statusBar
    private static let wide: CGFloat = 268, rim: CGFloat = 18, gap: CGFloat = 8
    private unowned let app: AppDelegate
    private(set) var panel: NSPanel?
    private(set) var shown: [Thoughts.Thought] = []
    /// The checks keep their hands off the real clipboard.
    var copy: (String) -> Void = { NSPasteboard.general.clearContents(); NSPasteboard.general.setString($0, forType: .string) }
    private var following: [NSObjectProtocol] = []

    init(app: AppDelegate) { self.app = app }

    func show(_ list: [Thoughts.Thought]) {
        guard !list.isEmpty else { return hide() }
        shown = list
        build(fresh: panel == nil)
    }
    /// Away, and still to be given back.
    func hide() {
        following.forEach(NotificationCenter.default.removeObserver); following = []
        panel?.orderOut(nil); panel = nil
        shown = []
    }
    /// Seen. From here on they are in the menu.
    func tuck() { app.thoughts.handed(shown); hide() }

    private func build(fresh: Bool) {
        let p = panel ?? {
            let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false
            p.level = Self.level; p.hidesOnDeactivate = false; p.isReleasedWhenClosed = false; p.animationBehavior = .none
            p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
            p.title = "Saved for later"
            return p
        }()
        p.appearance = Look.now.night ? NSAppearance(named: .darkAqua) : Look.now.day ? NSAppearance(named: .aqua) : nil

        func text(_ s: String, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor, lines: Int = 1) -> NSTextField {
            let l = lines == 1 ? NSTextField(labelWithString: s) : NSTextField(wrappingLabelWithString: s)
            l.font = roundedFont(size, weight); l.textColor = color; l.isSelectable = false
            l.maximumNumberOfLines = lines
            l.cell?.truncatesLastVisibleLine = true
            l.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            l.setContentHuggingPriority(.defaultLow, for: .horizontal)
            return l
        }
        func row(_ views: [NSView]) -> NSStackView { let r = NSStackView(views: views); r.spacing = 10; r.distribution = .fill; return r }
        let inside = Self.wide - 28, faint = NSColor(name: nil) { Touch.dark($0) ? .white.withAlphaComponent(0.65) : .black.withAlphaComponent(0.6) }
        var rows: [NSView] = [row([text("Saved for later", 12, .semibold, .secondaryLabelColor), BubbleButton("Later", filled: false) { [weak self] in self?.app.sounds.play(.tap); self?.tuck() }])]
        for t in shown.prefix(Self.rows) {
            let words = text(t.text, 13, .medium, .labelColor, lines: 2)
            words.preferredMaxLayoutWidth = inside - 52
            words.toolTip = t.text
            var took: PressButton!
            took = PressButton(image: symbol("doc.on.doc", 12, .semibold, faint)!, says: "Copy", near: 24) { [weak self] in
                self?.copy(t.text)
                self?.app.sounds.play(.tap)
                took.image = symbol("checkmark", 11, .bold, accent)
                took.needsDisplay = true
            }
            rows.append(row([words, took, PressButton(image: symbol("xmark", 11, .bold, faint)!, says: "Clear", near: 24) { [weak self] in
                guard let self else { return }
                app.sounds.play(.tap)
                app.thoughts.clear(t)
                show(shown.filter { $0 != t })
            }]))
        }
        if shown.count > Self.rows { rows.append(row([text("\(shown.count - Self.rows) more in the menu", 12, .medium, .secondaryLabelColor)])) }
        let stack = NSStackView(views: rows)
        stack.orientation = .vertical; stack.alignment = .leading; stack.spacing = 6
        stack.edgeInsets = NSEdgeInsets(top: 10, left: 16, bottom: 12, right: 12)
        stack.translatesAutoresizingMaskIntoConstraints = false
        for (i, r) in rows.enumerated() { r.widthAnchor.constraint(equalToConstant: inside + (i == 0 ? 6 : 0)).isActive = true } // "Later" has room around it, and ends where the crosses do
        let card = Paper()
        card.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)
        let root = NSView()
        root.addSubview(card)
        NSLayoutConstraint.activate([stack.topAnchor.constraint(equalTo: card.topAnchor), stack.bottomAnchor.constraint(equalTo: card.bottomAnchor), stack.leadingAnchor.constraint(equalTo: card.leadingAnchor), stack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
                                     card.widthAnchor.constraint(equalToConstant: Self.wide), card.centerXAnchor.constraint(equalTo: root.centerXAnchor), card.centerYAnchor.constraint(equalTo: root.centerYAnchor)])
        p.contentView = root
        p.setContentSize(NSSize(width: Self.wide + Self.rim * 2, height: card.fittingSize.height + Self.rim * 2))
        panel = p
        follow()
        p.orderFrontRegardless()
        guard fresh else { return }
        Feel.enter([card], rise: -8)
        for n in [NSWindow.didMoveNotification, NSWindow.didResizeNotification] {
            following.append(NotificationCenter.default.addObserver(forName: n, object: app.panel, queue: nil) { [weak self] _ in self?.follow() })
        }
    }

    /// Under the timer, or over it when there is no room.
    private func follow() {
        guard let panel, let timer = app.panel?.frame else { return }
        let size = NSSize(width: panel.frame.width - Self.rim * 2, height: panel.frame.height - Self.rim * 2)
        let screens = NSScreen.screens, middle = NSPoint(x: timer.midX, y: timer.midY)
        let r = Self.place(size, by: timer, in: (screens.first { $0.frame.contains(middle) } ?? NSScreen.main)?.visibleFrame ?? timer)
        panel.setFrameOrigin(NSPoint(x: r.minX - Self.rim, y: r.minY - Self.rim))
    }
    static func place(_ size: NSSize, by timer: NSRect, in area: NSRect) -> NSRect {
        let x = min(max(timer.midX - size.width / 2, area.minX + gap), area.maxX - size.width - gap)
        let under = timer.minY - gap - size.height
        return NSRect(origin: NSPoint(x: x.rounded(), y: (under >= area.minY ? under : min(timer.maxY + gap, area.maxY - size.height)).rounded()), size: size)
    }

    private final class Paper: NSView {
        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            shadow = NSShadow()
            layer?.cornerRadius = 18; layer?.cornerCurve = .continuous
            layer?.shadowOpacity = 0.22; layer?.shadowRadius = 9; layer?.shadowOffset = CGSize(width: 0, height: -3)
        }
        required init?(coder: NSCoder) { fatalError() }
        override var wantsUpdateLayer: Bool { true }
        override func updateLayer() {
            effectiveAppearance.performAsCurrentDrawingAppearance { layer?.backgroundColor = Look.paper.cgColor }
            layer?.borderWidth = Touch.firm || Look.now.night || Touch.dark(effectiveAppearance) ? 1 : 0
            layer?.borderColor = NSColor.labelColor.withAlphaComponent(Touch.firm ? 0.6 : 0.12).cgColor
        }
    }
}

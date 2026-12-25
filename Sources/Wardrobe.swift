import AppKit

/// What Pip has, behind Pip himself: he stands on top and changes as you pick. Only what is his is here, in groups that
/// turn up once there is something in them. The nine colors are his from the start, so there is always something to play with.
final class WardrobePage: NSView {
    enum Group: String, CaseIterable {
        case balls = "Colors", hats = "Hats", faces = "Glasses", necks = "Neck", backs = "Back", friends = "Friends"
        var spot: Gift.Spot { switch self { case .balls: .skin; case .hats: .head; case .faces: .face; case .necks: .neck; case .backs: .back; case .friends: .side } }
        init(_ s: Gift.Spot) { self = Self.allCases.first { $0.spot == s }! }
    }
    /// The one that was open last, for as long as the app runs.
    private static var last: Group?
    static let width: CGFloat = 380
    private static let tray = Shelf.width
    /// With only a few things there is nothing to sort yet: they lie in the first row, with the colors under them.
    private static let few = 5

    private unowned let app: AppDelegate
    private var game: Game { app.game }
    let pip: PipView
    private let few: Bool
    private var groups: [Group] = [], tabs: [WordTab] = [], group = Group.balls
    private let underline = CALayer(), shelf = Shelf()
    private(set) var tiles: [WearTile] = []
    private(set) var pick: NSSwitch?

    /// `open` is for the present, when one is waiting.
    init(_ app: AppDelegate, open: @escaping () -> Void) {
        self.app = app
        let things = app.game.things
        few = things.count <= Self.few
        pip = PipView(app.game.best == 0 ? .happy : .cheer, app.game.wearing, side: 176, tall: true) { [app] in app.sounds.play(.pip) }
        super.init(frame: .zero)
        groups = few ? [] : Group.allCases.filter { g in g == .balls || things.contains { $0.spot == g.spot } }
        group = Self.last.flatMap { groups.contains($0) ? $0 : nil } ?? things.last.map { Group($0.spot) } ?? .balls

        var y: CGFloat = 0
        pip.translatesAutoresizingMaskIntoConstraints = true
        pip.setFrameOrigin(NSPoint(x: (Self.width - pip.frame.width) / 2, y: 0)); addSubview(pip)
        y = pip.frame.height + 14
        if groups.count > 1 {
            tabs = groups.map { g in WordTab(g.rawValue) { [weak self] in self?.show(g) } }
            let free = Self.width - tabs.reduce(0) { $0 + $1.fittingSize.width }, gap = min(6, free / CGFloat(max(1, tabs.count - 1)))
            var x = (free - gap * CGFloat(tabs.count - 1)) / 2
            for t in tabs { t.frame = NSRect(x: x.rounded(), y: y, width: t.fittingSize.width, height: 26); x += t.frame.width + gap; addSubview(t) }
            wantsLayer = true
            underline.backgroundColor = accent.cgColor; underline.cornerRadius = 1.25; underline.zPosition = 1
            layer!.addSublayer(underline)
            y += 26 + 8
        }
        // The shelf fits what is in it. The page leaves room for the fullest group, so what is under the shelf never moves.
        let high = (few ? [.balls] : groups).map(height).max()!
        shelf.frame = NSRect(x: (Self.width - Self.tray) / 2, y: y, width: Self.tray, height: high); addSubview(shelf)
        y += high + 12

        let next = NextLine(game.nextLine, waits: game.waiting > 0, ends: game.nextPresent == nil, open: open)
        let picks = game.have.count > 2
        next.setFrameOrigin(NSPoint(x: picks ? 10 : ((Self.width - next.frame.width) / 2).rounded(), y: y)); addSubview(next)
        if picks {
            let s = NSSwitch(), words = NSTextField(labelWithString: "Pip's pick")
            s.controlSize = .mini; s.state = game.picks ? .on : .off
            s.target = self; s.action = #selector(switched(_:))
            words.font = roundedFont(12, .medium); words.textColor = .secondaryLabelColor
            for v in [words, s] as [NSView] { v.toolTip = "He dresses himself every morning"; v.setFrameSize(v.fittingSize); addSubview(v) }
            s.setAccessibilityLabel("Pip's pick. He dresses himself every morning")
            s.setFrameOrigin(NSPoint(x: Self.width - 10 - s.frame.width, y: y + (24 - s.frame.height) / 2))
            words.setFrameOrigin(NSPoint(x: s.frame.minX - 7 - words.frame.width, y: y + (24 - words.frame.height) / 2))
            pick = s
        }
        y += 24
        setFrameSize(NSSize(width: Self.width, height: y))
        widthAnchor.constraint(equalToConstant: Self.width).isActive = true
        heightAnchor.constraint(equalToConstant: y).isActive = true
        fill(from: 0)
    }
    required init?(coder: NSCoder) { fatalError() }
    override var isFlipped: Bool { true }

    // MARK: Groups

    private func his(_ g: Group) -> [Gift] { game.things.reversed().filter { few || $0.spot == g.spot } } // what came last is first
    private func height(_ g: Group) -> CGFloat {
        let n = his(g).count
        return few ? Shelf.height(Shelf.rows(n) + Shelf.rows(Pip.Tone.allCases.count), WearTile.small) : g == .balls ? Shelf.height(Shelf.rows(n + Pip.Tone.allCases.count), WearTile.small) : Shelf.height(Shelf.rows(n), Shelf.side(n))
    }
    func show(_ g: Group) {
        guard g != group, let a = groups.firstIndex(of: group), let b = groups.firstIndex(of: g) else { return }
        group = g; Self.last = g
        app.sounds.play(.tap)
        fill(from: b > a ? 1 : -1)
    }
    private func fill(from way: CGFloat) {
        for (t, g) in zip(tabs, groups) { t.on = g == group }
        if let t = tabs.first(where: { $0.on }) {
            CATransaction.begin(); CATransaction.setAnimationDuration(Feel.on && way != 0 ? 0.22 : 0); CATransaction.setAnimationTimingFunction(.init(controlPoints: 0.3, 0.9, 0.3, 1))
            underline.frame = CGRect(x: t.frame.midX - 9, y: t.frame.maxY - 3, width: 18, height: 2.5)
            CATransaction.commit()
        }
        let mine = his(group), mixed = few || group == .balls, side = mixed ? WearTile.small : Shelf.side(mine.count)
        let his: [WearTile] = mine.map { g in
            let t = WearTile(g.pictures(eyes: true), g.name, side) { [weak self] in self?.toggle(g) }
            t.gift = g
            return t
        }
        let colors: [WearTile] = !mixed ? [] : Pip.Tone.allCases.map { c in
            let t = WearTile([(c.mark.first ?? "pip") + "-body", "eyes-happy"], c.rawValue.capitalized, side) { [weak self] in self?.color(c) }
            t.tone = c
            return t
        }
        tiles = his + colors
        mark()
        shelf.show(few ? Shelf.lay(his) + Shelf.lay(colors) : Shelf.lay(tiles), high: height(group), from: way)
    }
    /// What is on lies in its hollow.
    private func mark() {
        let on = game.wearing, bare = !on.contains { Gift.of($0)?.spot == .skin }
        for t in tiles { t.on = t.gift.map { on.contains($0.id) } ?? (bare && t.tone == game.tone) }
    }

    // MARK: Dressing

    private func toggle(_ g: Gift) {
        let on = !game.wearing.contains(g.id)
        game.wear(g, on)
        changed(on ? g : nil)
    }
    private func color(_ t: Pip.Tone) { game.tone = t; changed(nil) }
    private func changed(_ new: Gift?) {
        app.dressPip()
        app.sounds.play(.tap)
        pip.wearing = game.wearing
        pip.hop(0.09)
        if let new { pip.putOn(new) }
        mark()
    }
    @objc private func switched(_ s: NSSwitch) {
        game.picks = s.state == .on
        app.dressPip()
        app.sounds.play(s.state == .on ? .up : .down)
        let was = pip.wearing
        pip.wearing = game.wearing
        if was != pip.wearing { pip.hop(0.09) }
        mark()
    }
}

/// One of the six words over the shelf. The line under the open one slides.
private final class WordTab: SoftButton {
    var on = false { didSet { if on != oldValue { setAccessibilityValue(on ? "chosen" : ""); needsDisplay = true } } }
    private var words: NSAttributedString { NSAttributedString(string: title, attributes: [.font: roundedFont(13, .semibold), .foregroundColor: on || hot ? NSColor.labelColor : .secondaryLabelColor]) }
    override var fittingSize: NSSize { NSSize(width: ceil(NSAttributedString(string: title, attributes: [.font: roundedFont(13, .semibold)]).size().width) + 18, height: 26) }
    override func mouseDown(with event: NSEvent) { fire() }
    override func feel(near: Bool, down: Bool) { needsDisplay = true }
    override func draw(_ dirtyRect: NSRect) { words.center(in: bounds, up: 2) }
}

/// The things of one group in rows, in a shallow tray. More than three rows scroll inside it.
final class Shelf: NSView {
    static let gap: CGFloat = 2, pad: CGFloat = 6
    /// Up to four in one row, up to ten in two, and then six to a row, as even as they come.
    static func rows(_ n: Int) -> Int { n <= 4 ? min(1, n) : n <= 10 ? 2 : (n + 5) / 6 }
    static func columns(_ n: Int) -> Int { n == 0 ? 1 : (n + rows(n) - 1) / rows(n) }
    /// The fewer there are, the bigger.
    static func side(_ n: Int) -> CGFloat { n <= 3 ? 112 : n == 4 ? 88 : n <= 8 ? 80 : n <= 10 ? 70 : WearTile.small }
    /// Three rows at most, and then the tops of the next, so it can be seen that there is more.
    static func height(_ rows: Int, _ side: CGFloat) -> CGFloat { CGFloat(min(3, rows)) * (side + gap) - gap + pad * 2 + (rows > 3 ? 20 : 0) }
    static func lay(_ tiles: [WearTile]) -> [[WearTile]] { let n = columns(tiles.count); return stride(from: 0, to: tiles.count, by: n).map { Array(tiles[$0..<min($0 + n, tiles.count)]) } }
    static let width: CGFloat = 372
    private var scroll: NSScrollView?
    private final class Floor: NSView { override var isFlipped: Bool { true } }
    override var isFlipped: Bool { true }
    override init(frame: NSRect) { super.init(frame: frame); wantsLayer = true; layerContentsRedrawPolicy = .duringViewResize; layer!.cornerRadius = 22; layer!.masksToBounds = true }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ dirtyRect: NSRect) {
        let dark = Touch.dark(effectiveAppearance)
        Touch.well(bounds, radius: 22, dark: dark, fill: NSColor(white: dark ? 1 : 0, alpha: dark ? 0.045 : 0.028))
    }

    func show(_ rows: [[WearTile]], high: CGFloat, from side: CGFloat) {
        let bounds = NSRect(x: 0, y: 0, width: bounds.width, height: high)
        if side != 0, Feel.on { NSAnimationContext.runAnimationGroup { $0.duration = 0.22; $0.timingFunction = .init(controlPoints: 0.2, 0.8, 0.2, 1); animator().setFrameSize(bounds.size) } } else { setFrameSize(bounds.size) }
        let old = scroll, step = (rows.first?.first?.frame.width ?? WearTile.small) + Self.gap, need = CGFloat(rows.count) * step - Self.gap + Self.pad * 2
        let s = NSScrollView(frame: bounds), all = Floor(frame: NSRect(x: 0, y: 0, width: bounds.width, height: max(bounds.height, need)))
        s.drawsBackground = false; s.hasVerticalScroller = need > bounds.height; s.scrollerStyle = .overlay; s.autohidesScrollers = true
        s.verticalScrollElasticity = s.hasVerticalScroller ? .automatic : .none; s.horizontalScrollElasticity = .none
        s.wantsLayer = true; s.layer!.cornerRadius = 22; s.layer!.masksToBounds = true
        // Fewer rows than there is room for stand in the middle.
        let top = Self.pad + max(0, bounds.height - need) / 2
        for (i, row) in rows.enumerated() {
            let left = (bounds.width - CGFloat(row.count) * step + Self.gap) / 2
            for (j, t) in row.enumerated() {
                t.setFrameOrigin(NSPoint(x: (left + CGFloat(j) * step).rounded(), y: (top + CGFloat(i) * step).rounded()))
                all.addSubview(t)
            }
        }
        s.documentView = all
        addSubview(s); scroll = s
        old?.removeFromSuperview()
        if side != 0, Feel.on, let l = all.layer ?? { all.wantsLayer = true; return all.layer }() {
            let a = CABasicAnimation(keyPath: "transform.translation.x"), f = CABasicAnimation(keyPath: "opacity")
            a.fromValue = side * 26; f.fromValue = 0
            for x in [a, f] { x.duration = 0.22; x.timingFunction = .init(controlPoints: 0.2, 0.8, 0.2, 1); l.add(x, forKey: x.keyPath) }
        }
    }
}

/// Something of Pip's. What he has on lies in a hollow of its own.
final class WearTile: SoftButton {
    static let small: CGFloat = 58
    var gift: Gift?, tone: Pip.Tone?
    var on = false { didSet { setAccessibilityValue(on ? "on" : "off"); if on != oldValue { needsDisplay = true } } }
    private var thing: Thing!
    override var corner: CGFloat { 17 + (bounds.width - Self.small) * 0.2 }

    init(_ pictures: [String], _ name: String, _ side: CGFloat, press: @escaping () -> Void) {
        super.init("", press: press)
        setFrameSize(NSSize(width: side, height: side))
        thing = Thing(in: layer!)
        toolTip = name
        setAccessibilityLabel(name); setAccessibilityValue("off")
        let big = (side * (pictures.contains("eyes-happy") ? 0.70 : 0.78)).rounded(), r = NSRect(x: (side - big) / 2, y: (side - big) / 2 + 1, width: big, height: big)
        // Read while the page is already there, so a full shelf opens at once.
        if !Stage.moves { thing.place(r, Icon.thumb(pictures, Int(big) * 2)); return }
        if let i = Icon.ready(pictures, Int(big) * 2) { thing.place(r, i); return }
        Self.queue.async { [weak self] in
            let i = Icon.thumb(pictures, Int(big) * 2)
            DispatchQueue.main.async {
                guard let self else { return }
                self.thing.place(r, i)
                guard Feel.on else { return }
                let f = CABasicAnimation(keyPath: "opacity"); f.fromValue = 0; f.duration = 0.16; self.thing.body.add(f, forKey: "show")
            }
        }
    }
    required init?(coder: NSCoder) { fatalError() }
    private static let queue = DispatchQueue(label: "wardrobe", qos: .userInitiated)
    override func feel(near: Bool, down: Bool) { thing.to(near: near, down: down) }
    override func draw(_ dirtyRect: NSRect) {
        if on { Touch.well(bounds.insetBy(dx: 2, dy: 2), radius: corner, dark: Touch.dark(effectiveAppearance), fill: accent.withAlphaComponent(0.15)) }
    }
}

/// How far the next present is, with the small box beside it. When one is waiting, a click goes to it.
private final class NextLine: SoftButton {
    private let waits: Bool, ends: Bool, line: String
    private var thing: Thing?
    override var corner: CGFloat { 12 }
    init(_ line: String, waits: Bool, ends: Bool, open: @escaping () -> Void) {
        self.waits = waits; self.ends = ends; self.line = line
        super.init("", press: open)
        isEnabled = waits
        setAccessibilityLabel(line)
        setFrameSize(NSSize(width: ceil(words.size().width) + (ends ? 0 : 28) + 2, height: 24))
        guard !ends else { return }
        thing = Thing(in: layer!)
        thing!.place(NSRect(x: 0, y: 2, width: 21, height: 21), Icon.thumb(["gift-back", "gift-front", "gift-lid"], 42))
    }
    required init?(coder: NSCoder) { fatalError() }
    override func feel(near: Bool, down: Bool) { if waits { thing?.to(near: near, down: down, height: 2) } }
    private var words: NSAttributedString {
        NSAttributedString(string: line, attributes: [.font: roundedFont(12, waits ? .semibold : .medium), .foregroundColor: waits ? NSColor.labelColor : .secondaryLabelColor])
    }
    override func draw(_ dirtyRect: NSRect) { words.draw(at: NSPoint(x: ends ? 0 : 28, y: (bounds.height - words.size().height) / 2)) }
}

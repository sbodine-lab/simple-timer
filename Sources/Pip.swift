import AppKit

/// Pip, the little dot who keeps you company. Drawn by Art/make-icons.py: one picture for each mood,
/// and each thing to wear as a picture of its own that fits over all of them.
enum Mood: String {
    case happy, hello, work, rest, cheer, wait, wow
    /// How wide and tall the dot is: it sinks when resting, shrinks a little when left alone and grows when glad.
    var pose: (wide: CGFloat, tall: CGFloat) {
        switch self {
        case .rest: return (1.05, 0.92)
        case .wait: return (0.93, 0.93)
        case .hello, .cheer: return (1.02, 1.02)
        case .wow: return (1.04, 1.04)
        case .happy, .work: return (1, 1)
        }
    }
}

/// Something Pip gets after a number of finished sessions.
struct Gift: Equatable {
    enum Spot { case head, face, neck, skin }
    let id: String, title: String, at: Int, spot: Spot

    static let santa = Gift(id: "santa", title: "Santa hat", at: 0, spot: .head)
    static let gold = Gift(id: "gold", title: "golden shine", at: 100, spot: .skin)
    /// Close together at first, then further apart.
    static let all = [
        Gift(id: "flower", title: "flower", at: 1, spot: .head), Gift(id: "bow", title: "bow tie", at: 3, spot: .neck),
        Gift(id: "glasses", title: "pair of glasses", at: 6, spot: .face), Gift(id: "party", title: "party hat", at: 10, spot: .head),
        Gift(id: "scarf", title: "scarf", at: 15, spot: .neck), Gift(id: "straw", title: "straw hat", at: 22, spot: .head),
        Gift(id: "medal", title: "medal", at: 30, spot: .neck), Gift(id: "grad", title: "graduation cap", at: 40, spot: .head),
        Gift(id: "tophat", title: "top hat", at: 52, spot: .head), Gift(id: "crown", title: "crown", at: 70, spot: .head), gold,
    ]
}

enum Pip {
    /// Something that stands above the dot.
    static func hat(_ wearing: [String]) -> Bool {
        for g in [Gift.santa] + Gift.all where g.spot == .head && g.id != "flower" && wearing.contains(g.id) { return true }
        return false
    }

    private static var pictures: [String: NSImage] = [:]
    static func picture(_ mood: Mood, _ wearing: [String]) -> NSImage {
        let things = ([Gift.santa] + Gift.all).map(\.id).filter { wearing.contains($0) && $0 != "gold" }
        let key = mood.rawValue + things.joined(separator: "+") + (wearing.contains("gold") ? "gold" : "")
        if let p = pictures[key] { return p }
        let layers = [(wearing.contains("gold") ? "gold-" : "pip-") + mood.rawValue] + things.map { "wear-" + $0 }
        let p = NSImage(size: NSSize(width: 640, height: 640))
        p.lockFocus()
        for l in layers { Icon.image(l).draw(in: NSRect(x: 0, y: 0, width: 640, height: 640), alpha: 1) }
        p.unlockFocus()
        pictures[key] = p
        return p
    }
}

/// Pip, somewhere on a page. Large ones breathe very slowly. Give Pip a tap for a little hop.
final class PipView: NSView {
    var mood: Mood { didSet { if mood != oldValue { needsDisplay = true } } }
    var wearing: [String] { didSet { if wearing != oldValue { needsDisplay = true } } }
    /// Nil lets clicks through to whatever is behind.
    var onTap: (() -> Void)?
    private let breathes: Bool

    init(_ mood: Mood, _ wearing: [String], side: CGFloat? = nil, onTap: (() -> Void)? = nil) {
        self.mood = mood; self.wearing = wearing; self.onTap = onTap
        breathes = side != nil
        // Without something on its head, the air above the dot is left out.
        let width = side ?? 10
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: width * (Pip.hat(wearing) ? PipView.shape : 0.76)))
        wantsLayer = true
        if let side {
            widthAnchor.constraint(equalToConstant: side).isActive = true
            heightAnchor.constraint(equalToConstant: frame.height).isActive = true
        }
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("Pip")
    }
    required init?(coder: NSCoder) { fatalError() }
    /// The pictures are square with air around them. As parts of the width: the height with room for a hat,
    /// how wide the dot itself is, and how high up its middle sits.
    static let shape: CGFloat = 0.95, dot: CGFloat = 0.69, middle: CGFloat = 0.36

    override func draw(_ dirtyRect: NSRect) {
        let side = bounds.width, (wide, tall) = mood.pose
        let big = side * max(wide, tall)
        Icon.fit(big, "pip " + mood.rawValue + wearing.joined(separator: "+")) { Pip.picture(mood, wearing) }
            .draw(in: NSRect(x: side * (1 - wide) / 2, y: -side * 0.045 * tall, width: side * wide, height: side * tall), alpha: 1)
    }
    /// A soft white edge, for standing on colors close to Pip's own.
    var rim = false {
        didSet {
            guard rim != oldValue, let layer else { return }
            layer.shadowColor = .white
            layer.shadowOffset = .zero
            layer.shadowRadius = 1.5
            layer.shadowOpacity = rim ? 0.9 : 0
        }
    }
    override func hitTest(_ point: NSPoint) -> NSView? { onTap == nil ? nil : super.hitTest(point) }
    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { tick(); onTap?(); hop() }

    private static var still: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    /// Stretched about a point on the dot's middle line, and lifted.
    private func pose(_ wide: CGFloat, _ tall: CGFloat, lift: CGFloat = 0, about y: CGFloat) -> CATransform3D {
        let x = bounds.width / 2
        var t = CATransform3DMakeTranslation(x, y + lift, 0)
        t = CATransform3DScale(t, wide, tall, 1)
        return CATransform3DTranslate(t, -x, -y, 0)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { breathe() }
    }

    /// The screen does this by itself, at a low rate, so it costs the app nothing. The small one on the timer keeps still.
    private func breathe(after delay: Double = 0) {
        guard breathes, let layer, !Self.still else { return }
        let a = CABasicAnimation(keyPath: "transform"), y = bounds.width * Self.middle
        a.fromValue = pose(1, 1, about: y)
        a.toValue = pose(1.035, 1.035, about: y)
        a.duration = mood == .rest ? 2.6 : 1.7
        a.autoreverses = true
        a.repeatCount = .infinity
        a.timingFunction = .init(name: .easeInEaseOut)
        a.beginTime = CACurrentMediaTime() + delay
        a.preferredFrameRateRange = .init(minimum: 15, maximum: 30, preferred: 30)
        layer.add(a, forKey: "breath")
    }

    /// One soft hop, under half a second, and only when something happens.
    func hop(_ height: CGFloat = 0.12) {
        guard let layer, !Self.still else { return }
        let a = CAKeyframeAnimation(keyPath: "transform"), up = bounds.width * height
        a.values = [pose(1, 1, about: 0), pose(1.07, 0.92, about: 0), pose(0.96, 1.05, lift: up, about: 0), pose(1.06, 0.94, about: 0), pose(1, 1, about: 0)]
        a.keyTimes = [0, 0.18, 0.5, 0.8, 1]
        a.timingFunctions = (0..<4).map { _ in .init(name: .easeInEaseOut) }
        a.duration = 0.46
        breathe(after: a.duration)
        layer.add(a, forKey: "hop")
    }
}

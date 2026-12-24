import AppKit

/// How things feel under your hand: buttons that give a little, and pages that settle in.
/// All of it runs on the screen's own clock and never holds up a click or a key.
enum Feel {
    static var on: Bool { Stage.moves && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    /// Brings views up into place one after the other. They can be used from the first moment.
    static func enter(_ views: [NSView], after: Double = 0, step: Double = 0.03, rise: CGFloat = 16) {
        guard on else { return }
        let start = CACurrentMediaTime() + after
        for (i, v) in views.enumerated() {
            guard let layer = v.layer else { continue }
            let up = CASpringAnimation(keyPath: "transform.translation.y")
            up.fromValue = v.superview?.isFlipped == true ? rise : -rise
            up.toValue = 0
            up.stiffness = 260; up.damping = 24; up.mass = 1
            up.duration = min(up.settlingDuration, 0.7)
            let show = CABasicAnimation(keyPath: "opacity")
            show.fromValue = 0; show.toValue = 1
            show.duration = 0.2
            show.timingFunction = .init(name: .easeOut)
            for a in [up, show] as [CAAnimation] { a.beginTime = start + Double(i) * step; a.fillMode = .backwards }
            layer.add(up, forKey: "rise"); layer.add(show, forKey: "show")
        }
    }
}

extension NSView {
    /// Goes to a new shape on a spring, from wherever it is now.
    func spring(to t: CATransform3D, stiffness: CGFloat = 480, damping: CGFloat = 21) {
        guard let layer else { return }
        let from = (layer.presentation() ?? layer).transform
        CATransaction.begin(); CATransaction.setDisableActions(true)
        layer.transform = t
        CATransaction.commit()
        guard Feel.on else { return }
        let a = CASpringAnimation(keyPath: "transform")
        a.fromValue = from; a.toValue = t
        a.stiffness = stiffness; a.damping = damping; a.mass = 1
        a.duration = min(a.settlingDuration, 0.8)
        layer.add(a, forKey: "spring")
    }
    /// Larger or smaller about its middle.
    func squeeze(_ s: CGFloat) {
        let x = bounds.midX, y = bounds.midY
        spring(to: CATransform3DTranslate(CATransform3DScale(CATransform3DMakeTranslation(x, y, 0), s, s, 1), -x, -y, 0))
    }
}

/// A button that swells a touch under the pointer and gives when pressed.
class SoftButton: NSButton {
    var swell: CGFloat { 1.05 }
    private var hot = false
    private var area: NSTrackingArea?

    override init(frame: NSRect) { super.init(frame: frame); wantsLayer = true }
    required init?(coder: NSCoder) { fatalError() }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let area { removeTrackingArea(area) }
        area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area!)
    }
    override func mouseEntered(with event: NSEvent) { hot = true; if Feel.on { squeeze(swell) } }
    override func mouseExited(with event: NSEvent) { hot = false; if Feel.on { squeeze(1) } }
    override func mouseDown(with event: NSEvent) {
        if Feel.on { squeeze(0.93) }
        super.mouseDown(with: event)
        if window != nil, Feel.on { squeeze(hot ? swell : 1) }
    }
}

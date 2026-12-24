import AppKit

private let minSize = NSSize(width: 100, height: 36), maxSize = NSSize(width: 1600, height: 900)
private let margin: CGFloat = 12

/// Where the timer is and how large: moving, snapping to the edges, resizing, and staying on the screen.
extension AppDelegate {
    /// Where it was last time, or in the top right corner.
    func putInPlace() {
        if let saved = SavedFrame.read(defaults) {
            panel.setFrame(saved, display: false)
            return keepOnScreen()
        }
        let mouse = NSEvent.mouseLocation, screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        if let area = screen?.visibleFrame { panel.setFrameOrigin(NSPoint(x: area.maxX - panel.frame.width - margin, y: area.maxY - panel.frame.height - margin)) }
    }

    /// A tiny timer grows just enough to ask something, then goes back.
    func makeRoom(_ needed: Bool) {
        let f = panel.frame
        if needed, tiny == nil, f.width < 150 || f.height < 56 {
            tiny = f.size
            let s = NSSize(width: max(f.width, 150), height: max(f.height, 56))
            panel.setFrame(clamped(NSRect(x: f.maxX - s.width, y: f.maxY - s.height, width: s.width, height: s.height)), display: true)
        } else if !needed, let s = tiny {
            tiny = nil
            setFrame(clamped(NSRect(x: f.maxX - s.width, y: f.maxY - s.height, width: s.width, height: s.height)))
        }
    }

    private func setFrame(_ frame: NSRect) {
        panel.setFrame(frame, display: true, animate: false)
        panel.invalidateShadow()
        SavedFrame.write(panel.frame, defaults)
    }

    private func area(for frame: NSRect) -> NSRect? {
        let middle = NSPoint(x: frame.midX, y: frame.midY)
        return (NSScreen.screens.first { $0.frame.contains(middle) } ?? panel.screen ?? NSScreen.main)?.visibleFrame
    }

    private func clamped(_ f: NSRect) -> NSRect {
        guard let area = area(for: f) else { return f }
        var f = f
        f.size.width = min(f.width, area.width)
        f.size.height = min(f.height, area.height)
        f.origin.x = min(max(f.minX, area.minX), area.maxX - f.width)
        f.origin.y = min(max(f.minY, area.minY), area.maxY - f.height)
        return f
    }

    func keepOnScreen() {
        let f = clamped(panel.frame)
        if f != panel.frame { setFrame(f) }
    }

    func windowMoved() {
        var f = clamped(panel.frame)
        if let area = area(for: f) {
            let reach: CGFloat = 40
            if f.minX - area.minX < reach { f.origin.x = area.minX + margin }
            else if area.maxX - f.maxX < reach { f.origin.x = area.maxX - f.width - margin }
            if f.minY - area.minY < reach { f.origin.y = area.minY + margin }
            else if area.maxY - f.maxY < reach { f.origin.y = area.maxY - f.height - margin }
        }
        if f.origin != panel.frame.origin { sounds.play(.snap); Touch.feel(.notch) }
        setFrame(f)
    }

    func windowResized() { setFrame(clamped(panel.frame)) }

    func resize(edges: Edges, from start: NSRect, by delta: NSSize, keepShape: Bool) {
        var size = start.size
        if edges.contains(.left) { size.width -= delta.width } else if edges.contains(.right) { size.width += delta.width }
        if edges.contains(.bottom) { size.height -= delta.height } else if edges.contains(.top) { size.height += delta.height }
        if keepShape {
            let sx = size.width / start.width, sy = size.height / start.height
            let s = edges.isDisjoint(with: [.left, .right]) ? sy : edges.isDisjoint(with: [.top, .bottom]) ? sx : max(sx, sy)
            size = Self.scaled(start.size, s)
        }
        size.width = min(max(size.width, minSize.width), maxSize.width).rounded()
        size.height = min(max(size.height, minSize.height), maxSize.height).rounded()
        // The edge you are not holding stays put.
        panel.setFrame(NSRect(x: edges.contains(.left) ? start.maxX - size.width : start.minX,
                              y: edges.contains(.bottom) ? start.maxY - size.height : start.minY,
                              width: size.width, height: size.height), display: true)
    }

    /// Scales while keeping the shape and staying inside the size limits.
    private static func scaled(_ size: NSSize, _ factor: CGFloat) -> NSSize {
        let low = max(minSize.width / size.width, minSize.height / size.height)
        let high = min(maxSize.width / size.width, maxSize.height / size.height)
        let f = max(low, min(high, factor))
        return NSSize(width: size.width * f, height: size.height * f)
    }

    func setSize(_ size: NSSize) {
        let old = panel.frame
        setFrame(clamped(NSRect(x: (old.midX - size.width / 2).rounded(), y: (old.midY - size.height / 2).rounded(),
                                width: size.width.rounded(), height: size.height.rounded())))
        view.showsSize = true
        hideSizeLabel?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.view.showsSize = false }
        hideSizeLabel = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7, execute: work)
    }

    func scale(by factor: CGFloat) { setSize(Self.scaled(panel.frame.size, factor)) }
    func bigger() { scale(by: 1.15); sounds.play(.tap) }
    func smaller() { scale(by: 1 / 1.15); sounds.play(.tap) }
}

/// The timer's place, kept between runs.
enum SavedFrame {
    private static let key = "frame"

    static func read(_ defaults: UserDefaults) -> NSRect? {
        guard let s = defaults.string(forKey: key) else { return nil }
        let r = NSRectFromString(s)
        return r.width >= 1 && r.height >= 1 ? r : nil
    }
    static func write(_ frame: NSRect, _ defaults: UserDefaults) { defaults.set(NSStringFromRect(frame), forKey: key) }

    /// Version 1 kept it under another name. Everything else it saved is read as is.
    static func adoptOld(_ defaults: UserDefaults) {
        guard defaults.string(forKey: key) == nil, let text = defaults.string(forKey: "NSWindow Frame SimpleTimerFrame") else { return }
        let n = text.split(separator: " ").prefix(4).compactMap { Double($0) }
        if n.count == 4 { write(NSRect(x: n[0], y: n[1], width: n[2], height: n[3]), defaults) }
    }
}

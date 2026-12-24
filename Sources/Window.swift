import AppKit

/// A plain window with no title. It is a panel, like the timer itself, so it can open on top of a
/// full screen app, and it takes the keyboard only when invited or clicked.
final class QuietWindow: NSPanel {
    var invited = false
    /// The arrow keys, for moving between pages and themes: 1 and -1 sideways, 4 and -4 for a row.
    var onArrow: ((Int) -> Void)?
    override func keyDown(with event: NSEvent) {
        guard let onArrow, let step = [123: -1, 124: 1, 125: 4, 126: -4][Int(event.keyCode)] else { return super.keyDown(with: event) }
        onArrow(step)
    }
    override var canBecomeKey: Bool { invited }
    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown, !isKeyWindow { invited = true; makeKey() }
        super.sendEvent(event)
    }
    override func resignKey() { super.resignKey(); invited = false }
    override func cancelOperation(_ sender: Any?) { close() }
    /// This one was closed.
    var onClosed: () -> Void = {}
    /// Called after any of these windows closes, so the app can hand the keyboard back.
    static var onClose: () -> Void = {}
    override func close() {
        let was = isVisible
        super.close()
        (contentView as? Stage)?.settle()
        if was { onClosed(); Self.onClose() }
    }

    convenience init() {
        self.init(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView, .nonactivatingPanel],
                  backing: .buffered, defer: false)
        title = "Simple Timer"
        titlebarAppearsTransparent = true
        titleVisibility = .hidden
        for b in [NSWindow.ButtonType.miniaturizeButton, .zoomButton] { standardWindowButton(b)?.isHidden = true }
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        animationBehavior = .none
        backgroundColor = .textBackgroundColor
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    func present(takeFocus: Bool) {
        // In the middle of the screen you are looking at, even if it was last open on another one.
        let opens = !isVisible && Feel.on
        if opens { alphaValue = 0 }
        let mouse = NSEvent.mouseLocation, here = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        if let here, !isVisible || screen != here {
            let area = here.visibleFrame
            setFrameOrigin(NSPoint(x: (area.midX - frame.width / 2).rounded(), y: (area.midY - frame.height / 2 + area.height * 0.03).rounded()))
        }
        if takeFocus { invited = true; makeKeyAndOrderFront(nil) } else { orderFrontRegardless() }
        guard opens else { return }
        NSAnimationContext.runAnimationGroup { $0.duration = 0.16; $0.timingFunction = .init(name: .easeOut); animator().alphaValue = 1 }
        // Nothing fades while the Mac is locked. Whatever comes up then is there when you are back.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in if let self, alphaValue < 1 { alphaValue = 1 } }
    }
}

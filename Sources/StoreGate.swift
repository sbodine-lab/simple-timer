import AppKit
import StoreKit

/// Mac-only, full-app non-consumable. StoreKit is the only source of ownership.
@MainActor
final class StoreGate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static let productID = "com.sbodinelab.pipthetimer.full"
    private var unlocked: AppDelegate?
    private var product: Product?
    private var updates: Task<Void, Never>?
    private var busy = false
    private var panel: NSWindow?
    private let buy = NSButton()
    private let restore = NSButton()
    private let status = NSTextField(wrappingLabelWithString: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        let bar = NSMenu(), item = NSMenuItem(), menu = NSMenu()
        menu.addItem(withTitle: "Quit Pip the Timer", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.submenu = menu
        bar.addItem(item)
        NSApp.mainMenu = bar
        updates = Task {
            for await result in Transaction.updates {
                guard case .verified(let tx) = result, tx.productID == Self.productID else { continue }
                if tx.revocationDate != nil {
                    await tx.finish()
                    if unlocked != nil { NSApp.terminate(nil) }
                    else { show("This purchase is no longer active.") }
                } else if Self.valid(tx) {
                    start()
                    await tx.finish()
                }
            }
        }
        Task {
            if await ownsPip() { start(); return }
            guard unlocked == nil else { return }
            show("Checking the Mac App Store…")
            await load()
        }
    }

    private static func valid(_ tx: Transaction) -> Bool {
        tx.productID == productID && tx.productType == .nonConsumable && tx.revocationDate == nil
    }

    private func ownsPip() async -> Bool {
        for await result in Transaction.currentEntitlements {
            if case .verified(let tx) = result, Self.valid(tx) { return true }
        }
        return false
    }

    private func start() {
        guard unlocked == nil else { return }
        panel?.orderOut(nil)
        panel = nil
        let timer = AppDelegate()
        unlocked = timer
        NSApp.delegate = timer
        timer.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification, object: NSApp))
    }

    private func show(_ message: String) {
        guard unlocked == nil else { return }
        if panel == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 450, height: 500), styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered, defer: false)
            w.isReleasedWhenClosed = false
            w.title = "Pip the Timer"
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            w.delegate = self
            let pip = NSImageView(image: Pip.picture(.cheer, []))
            pip.imageScaling = .scaleProportionallyUpOrDown
            pip.setAccessibilityLabel("Pip")
            let title = NSTextField(labelWithString: "Can I move in?")
            title.font = roundedFont(32, .bold)
            let detail = NSTextField(wrappingLabelWithString: "I’ll keep time, help you find your way back to work and build us a town. I call the attic!")
            detail.font = roundedFont(16, .medium)
            let terms = NSTextField(labelWithString: "The whole Mac app. Pay once. No subscription.")
            terms.font = roundedFont(14, .semibold)
            for label in [detail, status] {
                label.alignment = .center
                label.maximumNumberOfLines = 3
                label.preferredMaxLayoutWidth = 370
                label.widthAnchor.constraint(equalToConstant: 370).isActive = true
            }
            status.font = .systemFont(ofSize: 13)
            status.textColor = .secondaryLabelColor
            status.heightAnchor.constraint(equalToConstant: 50).isActive = true
            buy.bezelStyle = .rounded
            buy.controlSize = .large
            buy.bezelColor = .systemPink
            buy.target = self
            buy.action = #selector(purchase)
            restore.title = "Restore Purchases"
            restore.bezelStyle = .rounded
            restore.target = self
            restore.action = #selector(recover)
            let column = NSStackView(views: [pip, title, detail, terms, buy, restore, status])
            column.orientation = .vertical
            column.alignment = .centerX
            column.spacing = 12
            column.setCustomSpacing(20, after: detail)
            column.translatesAutoresizingMaskIntoConstraints = false
            let content = w.contentView!
            content.addSubview(column)
            NSLayoutConstraint.activate([
                pip.widthAnchor.constraint(equalToConstant: 132), pip.heightAnchor.constraint(equalToConstant: 132),
                column.centerXAnchor.constraint(equalTo: content.centerXAnchor),
                column.centerYAnchor.constraint(equalTo: content.centerYAnchor, constant: 8)
            ])
            panel = w
            w.center()
            w.makeKeyAndOrderFront(nil)
            NSApp.activate()
        }
        status.stringValue = message
        buy.title = product.map { "Unlock Pip · " + $0.displayPrice } ?? "Check Availability"
        buy.isEnabled = !busy
        restore.isEnabled = !busy
    }

    func windowWillClose(_ notification: Notification) {
        if unlocked == nil { NSApp.terminate(nil) }
    }

    private func load() async {
        busy = true
        show("Checking the Mac App Store…")
        var message = "Pip isn’t available in the store yet. Please try again later."
        do {
            product = try await Product.products(for: [Self.productID]).first { $0.id == Self.productID && $0.type == .nonConsumable }
            if product != nil { message = "Already bought Pip? Restore with the same Apple Account." }
        } catch { message = "Couldn’t reach the Mac App Store. Check your connection and try again." }
        busy = false
        show(message)
    }

    @objc private func purchase() {
        guard !busy else { return }
        guard let product else { Task { await load() }; return }
        busy = true
        show("Waiting for the App Store…")
        Task {
            var message = "Pip couldn’t verify the purchase. Try Restore Purchases."
            do {
                switch try await product.purchase() {
                case .success(.verified(let tx)) where Self.valid(tx):
                    start()
                    await tx.finish()
                    return
                case .pending: message = "Waiting for approval. Pip will unlock once it comes through."
                case .userCancelled: message = "Purchase canceled. You can come back anytime."
                default: break
                }
            } catch { message = "The purchase didn’t finish. Try again or restore a previous purchase." }
            busy = false
            show(message)
        }
    }

    @objc private func recover() {
        guard !busy else { return }
        busy = true
        show("Looking for your purchase…")
        Task {
            var message = "No Pip purchase found. Check the Apple Account you used to buy it."
            do {
                try await AppStore.sync()
                if await ownsPip() { start(); return }
            } catch { message = "Couldn’t restore your purchase. Sign in to the App Store and try again." }
            busy = false
            show(message)
        }
    }
}

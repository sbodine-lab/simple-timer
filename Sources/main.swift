import AppKit

let app = NSApplication.shared
let delegate = MainActor.assumeIsolated { StoreGate() }
app.delegate = delegate
app.setActivationPolicy(.regular)
withExtendedLifetime(delegate) { app.run() }

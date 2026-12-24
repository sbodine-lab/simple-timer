import AppKit

enum Settings {
    private static let frameKey = "frame"

    static func savedFrame(_ defaults: UserDefaults) -> NSRect? {
        guard let s = defaults.string(forKey: frameKey) else { return nil }
        let r = NSRectFromString(s)
        return r.width >= 1 && r.height >= 1 ? r : nil
    }

    static func saveFrame(_ frame: NSRect, _ defaults: UserDefaults) {
        defaults.set(NSStringFromRect(frame), forKey: frameKey)
    }

    /// Version 1 kept the window's place under another name. Everything else it saved is read as is.
    static func adoptOldFrame(_ defaults: UserDefaults) {
        guard defaults.string(forKey: frameKey) == nil,
              let text = defaults.string(forKey: "NSWindow Frame SimpleTimerFrame") else { return }
        let n = text.split(separator: " ").prefix(4).compactMap { Double($0) }
        if n.count == 4 { saveFrame(NSRect(x: n[0], y: n[1], width: n[2], height: n[3]), defaults) }
    }
}

import AppKit

/// A small dated copy of everything you have earned: sessions, goals, deadlines and what Pip wears. One for each day, the last two weeks.
final class Backups {
    static let keys = ["game.sessions", "game.labels", "game.goals", "game.size", "game.best", "game.prizes", "game.label", "pip.wearing", "pip.kept", "pip.tone", "pip.have", "pip.queue", "pip.opened", "pip.noWorld", "pip.auto", "pip.pick", "pip.picked", "pip.own", "pip.moves", "town.starter", "town.since10", "themes.kept", "aims", "deadlines", "you.name", "town.name", "postcard.month", "postcard.wore", "worlds.kept", "guests.met", "thoughts"]
    static let kept = 14
    struct Copy { var day: String, sessions: Int, file: URL }
    private let defaults: UserDefaults, folder: URL

    /// Outside the app the copies go to a folder nobody minds.
    static var home: URL {
        guard let id = Bundle.main.bundleIdentifier else { return FileManager.default.temporaryDirectory.appendingPathComponent("Simple Timer Tests/Backups") }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        guard id == "local.simpletimer" else { return support.appendingPathComponent(id + "/Backups") }
        // The app used to be called Simple Timer. Its folder moves over once, with everything in it.
        let old = support.appendingPathComponent("Simple Timer"), new = support.appendingPathComponent("Pip the Timer"), files = FileManager.default
        if files.fileExists(atPath: old.path), !files.fileExists(atPath: new.path) { try? files.moveItem(at: old, to: new) }
        return new.appendingPathComponent("Backups")
    }
    init(defaults: UserDefaults, folder: URL = Backups.home) { self.defaults = defaults; self.folder = folder }

    private func read(_ file: URL) -> [String: Any]? {
        guard let d = try? Data(contentsOf: file) else { return nil }
        return (try? PropertyListSerialization.propertyList(from: d, format: nil)) as? [String: Any]
    }
    private func count(_ d: [String: Any]) -> Int { (d["game.sessions"] as? [Any])?.count ?? 0 }
    private func write(_ d: [String: Any], _ name: String) -> Bool {
        guard let data = try? PropertyListSerialization.data(fromPropertyList: d, format: .binary, options: 0) else { return false }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return (try? data.write(to: folder.appendingPathComponent(name + ".plist"), options: .atomic)) != nil
    }

    /// Today's copy never gets smaller, so a mistake can always be taken back. Nothing is copied when there is nothing yet.
    @discardableResult
    func keep(_ day: String) -> Bool {
        var d: [String: Any] = [:]
        for k in Self.keys { d[k] = defaults.object(forKey: k) }
        guard ["game.sessions", "aims", "deadlines"].contains(where: { !((d[$0] as? [Any]) ?? []).isEmpty }) else { return false }
        if let old = read(folder.appendingPathComponent(day + ".plist")), count(old) > count(d) { return false }
        guard write(d, day) else { return false }
        for old in all.dropFirst(Self.kept) { try? FileManager.default.removeItem(at: old.file) }
        return true
    }
    /// Newest first.
    var all: [Copy] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "plist" && $0.lastPathComponent.count == 16 }.sorted { $0.lastPathComponent > $1.lastPathComponent }
            .compactMap { f in read(f).map { Copy(day: f.deletingPathExtension().lastPathComponent, sessions: count($0), file: f) } }
    }
    /// What is there now is put aside first, as "before-restoring".
    func restore(_ c: Copy) -> Bool {
        guard let d = read(c.file) else { return false }
        var now: [String: Any] = [:]
        for k in Self.keys { now[k] = defaults.object(forKey: k) }
        guard write(now, "before-restoring") else { return false }
        for k in Self.keys { if let v = d[k] { defaults.set(v, forKey: k) } else { defaults.removeObject(forKey: k) } }
        return true
    }
}

extension AppDelegate {
    func openBackups() {
        let all = backups.all, a = NSAlert(), read = DateFormatter(), show = DateFormatter()
        read.dateFormat = "yyyy-MM-dd"; show.dateStyle = .medium
        NSApp.activate()
        guard !all.isEmpty else {
            a.messageText = "No backups yet"
            a.informativeText = "The first one is made tomorrow."
            a.runModal()
            return
        }
        a.messageText = "Restore a backup?"
        a.informativeText = "Choose a day to restore your town, deadlines and outfits. Pip saves a copy of your current data first."
        let pick = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 240, height: 26))
        for c in all { pick.menu?.addItem(NSMenuItem(title: "\(read.date(from: c.day).map(show.string) ?? c.day), \(c.sessions) session\(c.sessions == 1 ? "" : "s")", action: nil, keyEquivalent: "")) }
        a.accessoryView = pick
        a.addButton(withTitle: "Restore"); a.addButton(withTitle: "Cancel")
        guard a.runModal() == .alertFirstButtonReturn, backups.restore(all[pick.indexOfSelectedItem]) else { return }
        reload()
        sounds.play(.land)
    }
}

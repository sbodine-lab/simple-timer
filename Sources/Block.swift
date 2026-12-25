import AppKit

/// Sites that do not open. Every tab showing one, in every window and profile, goes to a page with Pip and your own words on it.
/// Nothing on the Mac is changed for this: no password, no system file. With the app closed or gone, nothing is blocked.
/// The list and the words stay in the settings on this Mac.
final class Blocker {
    static let usualWords = "You saved this time for something you care about. Let's go back together."

    private let defaults: UserDefaults
    private(set) var sites: [String] { didSet { defaults.set(sites, forKey: "block.sites"); check() } }
    /// What going there costs you, in your own words.
    var words: String {
        get { let w = defaults.string(forKey: "block.words") ?? ""; return w.isEmpty ? Self.usualWords : w }
        set { defaults.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: "block.words") }
    }
    /// Or only while a timer runs.
    var always: Bool { didSet { defaults.set(always, forKey: "block.always"); check() } }
    var working = false { didSet { if working != oldValue { check() } } }
    var on: Bool { !sites.isEmpty && (always || working) }

    /// One was opened, in the tab in front.
    var onCaught: (String) -> Void = { _ in }
    var onDenied: (String, Bool) -> Void = { _, _ in }
    /// Tests never look at the real browsers.
    var looks = true
    private var timer: Timer?, busy = false
    private let queue = DispatchQueue(label: "block", qos: .userInitiated)

    init(defaults: UserDefaults) {
        self.defaults = defaults
        sites = defaults.stringArray(forKey: "block.sites") ?? []
        always = defaults.object(forKey: "block.always") as? Bool ?? true
    }

    // MARK: The list

    /// "Instagram, https://www.reddit.com/r/all" is instagram.com and reddit.com.
    static func read(_ typed: String) -> [String] {
        var all: [String] = []
        for w in typed.split(whereSeparator: { ",;\n ".contains($0) }) {
            var s = w.lowercased()
            if !s.contains(".") { s += ".com" }
            if !s.contains("://") { s = "https://" + s }
            guard let h = Focus.host(s, asTyped: true), h.contains("."), !h.hasPrefix("."), !h.hasSuffix("."), !all.contains(h) else { continue }
            all.append(h)
        }
        return all
    }
    func set(_ new: [String]) { if new != sites { sites = new } }

    /// The site on the list that this address belongs to.
    func match(_ address: String) -> String? {
        guard let u = URLComponents(string: address), ["http", "https"].contains(u.scheme?.lowercased() ?? ""), let h = u.host?.lowercased() else { return nil }
        return Self.match(h, sites)
    }
    /// Under any of its names: x.com is twitter.com too.
    private static func match(_ host: String, _ sites: [String]) -> String? {
        sites.first { Focus.addresses(of: $0).contains { host == $0 || host.hasSuffix("." + $0) } }
    }

    // MARK: Watching

    /// Looks only while a browser is in front, and not at all with nothing to block.
    func check() {
        let front = NSWorkspace.shared.frontmostApplication, watch = looks && on && Browser.of(front) != nil
        if watch, timer == nil {
            let t = Timer(timeInterval: 0.8, repeats: true) { [weak self] _ in self?.sweep() }
            t.tolerance = 0.2
            RunLoop.main.add(t, forMode: .common)
            timer = t
        } else if !watch { timer?.invalidate(); timer = nil }
        if watch { sweep() }
    }

    private func sweep() {
        guard on, !busy, let front = NSWorkspace.shared.frontmostApplication, let browser = Browser.of(front), let id = front.bundleIdentifier else { return check() }
        busy = true
        _ = Self.picture // drawn here, on the main thread
        let pid = front.processIdentifier, list = sites, words = words
        queue.async { [weak self] in
            guard let self else { return }
            let found = browser.turnAway(pid) { address in
                // Asked with the list as it was, away from the main thread.
                guard let u = URLComponents(string: address), let h = u.host?.lowercased(), ["http", "https"].contains(u.scheme?.lowercased() ?? ""),
                      let site = Self.match(h, list) else { return nil }
                return Self.page(site, words)?.absoluteString
            }
            DispatchQueue.main.async {
                self.busy = false
                self.onDenied(id, found.denied)
                if let a = found.front, let site = self.match(a) { self.onCaught(Focus.site(site).name) }
            }
        }
    }

    // MARK: The page

    static var folder: URL { Backups.home.deletingLastPathComponent().appendingPathComponent("Blocked") }
    static func isOwn(_ address: String?) -> Bool { address.map { $0.hasPrefix("file:") && $0.contains("/Blocked/") } ?? false }

    /// A file on this Mac, so no site or server ever hears about it.
    static func page(_ site: String, _ words: String) -> URL? {
        let file = folder.appendingPathComponent(site.filter { $0.isLetter || $0.isNumber || ".-".contains($0) } + ".html"), text = html(Focus.site(site).name, words)
        if (try? String(contentsOf: file, encoding: .utf8)) == text { return file }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            try text.write(to: file, atomically: true, encoding: .utf8)
            return file
        } catch { return URL(string: "about:blank") }
    }
    static func html(_ name: String, _ words: String) -> String {
        func safe(_ s: String) -> String { ["&": "&amp;", "<": "&lt;", ">": "&gt;", "\"": "&quot;"].reduce(into: s.replacingOccurrences(of: "&", with: "\u{0}")) { t, r in t = t.replacingOccurrences(of: r.key == "&" ? "\u{0}" : r.key, with: r.value) } }
        return """
        <!doctype html><html lang="en"><meta charset="utf-8"><title>Not \(safe(name))</title>
        <meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src data:; style-src 'unsafe-inline'">
        <style>
        :root { color-scheme: light dark }
        body { margin: 0; min-height: 100vh; display: grid; place-content: center; justify-items: center; text-align: center; background: light-dark(#fff, #1c1c1e); color: light-dark(#1d1d1f, #f5f5f7); font-family: ui-rounded, system-ui, sans-serif }
        img { width: 200px } h1 { font-size: 40px; margin: 12px 0 8px } p { font-size: 19px; line-height: 1.5; margin: 0; max-width: 30em; white-space: pre-line; text-wrap: balance; opacity: .75 }
        @media (prefers-reduced-motion: no-preference) { img { transform-origin: 50% 62%; animation: rock 1.5s ease-in-out } }
        @keyframes rock { 0%, 100% { transform: none } 12% { transform: translateX(16px) rotate(14deg) } 34% { transform: translateX(-10px) rotate(-8deg) } 56% { transform: translateX(5px) rotate(4deg) } 78% { transform: translateX(-2px) rotate(-2deg) } }
        </style><img alt="Pip" src="data:image/png;base64,\(picture)"><h1>Not \(safe(name))</h1><p>\(safe(words))</p></html>
        """
    }
    private static let picture: String = {
        let i = Pip.picture(.doubt, []), rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 400, pixelsHigh: 400, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let k = min(400 / i.size.width, 400 / i.size.height), w = i.size.width * k, h = i.size.height * k
        let old = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        i.draw(in: NSRect(x: (400 - w) / 2, y: (400 - h) / 2, width: w, height: h))
        NSGraphicsContext.current = old
        return rep.representation(using: .png, properties: [:])?.base64EncodedString() ?? ""
    }()
}

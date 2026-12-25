import AppKit

/// What changed in each version, from CHANGELOG.md. In the Help menu and behind the version number in Settings.
final class News {
    static let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? newest
    /// The first line of the changelog. build.sh takes it from there too.
    static var newest: String { String(text.prefix { $0 != "\n" }.dropFirst(2)) }
    private(set) var window: QuietWindow?

    static var text: String {
        let here = Bundle.main.url(forResource: "CHANGELOG", withExtension: "md") ?? URL(fileURLWithPath: "CHANGELOG.md")
        return (try? String(contentsOf: here, encoding: .utf8)) ?? ""
    }

    static func styled(_ text: String) -> NSAttributedString {
        let out = NSMutableAttributedString()
        func add(_ s: String, _ font: NSFont, _ color: NSColor, before: CGFloat = 0, after: CGFloat = 0, hang: CGFloat = 0) {
            let p = NSMutableParagraphStyle()
            p.paragraphSpacingBefore = before; p.paragraphSpacing = after; p.headIndent = hang; p.lineSpacing = 2
            p.tabStops = [NSTextTab(textAlignment: .left, location: 14)]
            out.append(NSAttributedString(string: s + "\n", attributes: [.font: font, .foregroundColor: color, .paragraphStyle: p]))
        }
        for line in text.split(separator: "\n").map(String.init) {
            if line.hasPrefix("# ") { add(String(line.dropFirst(2)), roundedFont(20, .bold), .labelColor, before: out.length == 0 ? 0 : 22) }
            else if line.hasPrefix("- ") { add("•\t" + line.dropFirst(2), .systemFont(ofSize: 13), .labelColor, after: 4, hang: 14) }
            else { add(line, .systemFont(ofSize: 11), .secondaryLabelColor, after: 6) }
        }
        return out
    }

    func show(takeFocus: Bool) {
        let w = window ?? build()
        window = w
        w.present(takeFocus: takeFocus)
    }

    private func build() -> QuietWindow {
        let w = QuietWindow(), size = NSSize(width: 420, height: 520)
        let root = NSView(frame: NSRect(origin: .zero, size: size))
        let title = NSTextField(labelWithString: "What's new")
        title.font = roundedFont(24, .bold)
        title.frame = NSRect(x: 30, y: size.height - 76, width: 300, height: 34)
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: size.width, height: size.height - 88))
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        let t = NSTextView(frame: scroll.bounds)
        t.isEditable = false
        t.drawsBackground = false
        t.textContainerInset = NSSize(width: 27, height: 8)
        t.autoresizingMask = .width
        t.textStorage?.setAttributedString(Self.styled(Self.text))
        scroll.documentView = t
        root.addSubview(title); root.addSubview(scroll)
        w.contentView = root
        w.setContentSize(size)
        return w
    }
}

extension AppDelegate {
    func openNews() { sounds.play(.tap); news.show(takeFocus: true) }
    func openAbout() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(options: [.credits: NSAttributedString(string: "A little company while you work, and a town to remember what you've done.", attributes: [
            .font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor])])
    }
}

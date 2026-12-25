import AppKit

/// What a theme does to everything but the timer: the page, the one accent and the air over the town.
/// Classic is a white page with Pip's coral on it. The town keeps its own time of day, and Pip the color you gave them.
struct Look {
    var page = (light: 0xFFFFFF, dark: 0x1E1E1E), accent = 0xFA4761
    /// Words on the accent.
    var word = 0xFFFFFF
    /// Some are dark at noon too.
    var night = false
    /// And one is light at night too.
    var day = false
    /// A breath of this in the sky.
    var air: Int?

    static func of(_ t: Theme) -> Look {
        switch t {
        case .original: Look()
        case .snow: Look(page: (0xFFFFFF, 0xFFFFFF), accent: 0x26262A, day: true)
        case .lavender: Look(page: (0xFBFAFE, 0x1F1B29), accent: 0x7D62BE, air: 0xCDBEEE)
        case .cobalt: Look(page: (0xFAFBFF, 0x141A2E), accent: 0x2F5FE3, air: 0x7FA0F2)
        case .cloud: Look(page: (0xF8FBFD, 0x18212A), accent: 0x3A78AB, air: 0xBFDDF2)
        case .mono: Look(page: (0x141415, 0x141415), accent: 0xEDEDEF, word: 0x141415, night: true, air: 0x77777C)
        case .clay: Look(page: (0xFCF7F2, 0x251D18), accent: 0xC75D3E, air: 0xF0B495)
        case .matcha: Look(page: (0xF9F9F2, 0x1B2019), accent: 0x5D8040, air: 0xC6D8A8)
        case .blossom: Look(page: (0xFEF8F9, 0x251B1F), accent: 0xD4527A, air: 0xF7BFCD)
        case .tide: Look(page: (0x0F2534, 0x0F2534), accent: 0x45BFC6, word: 0x08222D, night: true, air: 0x1F8FA0)
        case .horizon: Look(page: (0xFAF8FC, 0x1D1A2A), accent: 0x6A5FC4, air: 0xE79A86)
        case .aurora: Look(page: (0x0E1530, 0x0E1530), accent: 0x62DDB0, word: 0x06241C, night: true, air: 0x3FB59A)
        case .moon: Look(page: (0x14162E, 0x14162E), accent: 0xEBDCB2, word: 0x1B1C36, night: true, air: 0x5A5FA8)
        case .citrus: Look(page: (0xFFFCF3, 0x221D10), accent: 0xC4680A, air: 0xFFD98A)
        case .melon: Look(page: (0xFFF9F7, 0x251A1B), accent: 0x3C8847, air: 0xFFB3AB)
        case .christmas: Look(page: (0xFCFAF6, 0x14231B), accent: 0xBE2733, air: nil)
        case .frost: Look(page: (0xF6FCFD, 0x131F24), accent: 0x19758C, air: 0xBDE8F0)
        case .cocoa: Look(page: (0xFCF8F5, 0x221813), accent: 0x9A5638, air: 0xD9B8A4)
        case .bubblegum: Look(page: (0xFFF7FB, 0x27161F), accent: 0xCB3479, air: 0xFBB8D7)
        case .caramel: Look(page: (0xFDF9F3, 0x231A11), accent: 0xA15F1C, air: 0xE9C08F)
        case .puddle: Look(page: (0xF7FAFB, 0x161E22), accent: 0x3F7086, air: 0xA9C6D2)
        case .thunder: Look(page: (0x1A1F2B, 0x1A1F2B), accent: 0xF2C53D, word: 0x2B2410, night: true, air: 0x5B6680)
        case .lagoon: Look(page: (0xF5FCFB, 0x10211F), accent: 0x117D73, air: 0x9BE5DA)
        case .sandbar: Look(page: (0xFFFBF3, 0x201C13), accent: 0x1F7A85, air: 0xBFE6E2)
        case .ember: Look(page: (0x1C0F0D, 0x1C0F0D), accent: 0xFF9A5C, word: 0x33140A, night: true, air: 0xB4532E)
        case .pine: Look(page: (0xF7FAF7, 0x122019), accent: 0x2F7858, air: 0x9CC7AE)
        case .orbit: Look(page: (0x0F0E22, 0x0F0E22), accent: 0xF0A878, word: 0x2A1530, night: true, air: 0x5A54B0)
        case .comet: Look(page: (0x0B1226, 0x0B1226), accent: 0x8DBBF5, word: 0x0B1B3A, night: true, air: 0x4A78BE)
        case .apple: Look(page: (0xFAFCF3, 0x191F11), accent: 0xC5342C, air: 0xCDE59A)
        case .wheat: Look(page: (0xFFFBF0, 0x211B0E), accent: 0x8A6212, air: 0xF0D48C)
        case .pumpkin: Look(page: (0xFEF9F5, 0x20142A), accent: 0xB9500F, air: 0xF2A877)
        case .phantom: Look(page: (0x150E26, 0x150E26), accent: 0xB492F0, word: 0x1F1038, night: true, air: 0x6A46A2)
        case .maple: Look(page: (0xFFF9F4, 0x241912), accent: 0xBC4A1C, air: 0xF7B98E)
        case .plum: Look(page: (0xFDF8FA, 0x21121D), accent: 0xA8487A, air: 0xD49CBC)
        }
    }

    /// The one in use, and its colors ready to paint with.
    private(set) static var now = Look()
    private(set) static var accent = color(Look().accent), word = NSColor.white, paper = NSColor.textBackgroundColor
    /// The accent for words. On a dark page it is a little lighter, so it can still be read.
    private(set) static var accentWords = accent
    static var air: NSColor? { now.air.map(color) }

    static func wear(_ t: Theme) {
        let l = of(t)
        now = l
        accent = color(l.accent); word = color(l.word)
        accentWords = t == .original ? accent : NSColor(name: nil) { color(readable(l.accent, on: Touch.dark($0) ? l.page.dark : l.page.light)) }
        paper = t == .original ? .textBackgroundColor : NSColor(name: nil) { color(Touch.dark($0) ? l.page.dark : l.page.light) }
        for w in NSApp.windows { (w as? QuietWindow)?.dress() }
    }
    /// How well two colors can be told apart, from 1 to 21. Words need 4.5, and 3 when they are large and bold.
    static func contrast(_ a: Int, _ b: Int) -> Double {
        func light(_ v: Int) -> Double {
            func part(_ s: Int) -> Double { let c = Double(v >> s & 255) / 255; return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
            return 0.2126 * part(16) + 0.7152 * part(8) + 0.0722 * part(0)
        }
        let x = light(a), y = light(b)
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }
    static func between(_ a: Int, _ b: Int, _ t: Double) -> Int {
        func part(_ s: Int) -> Int { let x = Double(a >> s & 255), y = Double(b >> s & 255); return Int((x + (y - x) * t).rounded()) << s }
        return part(16) | part(8) | part(0)
    }
    /// The color itself, or as much lighter or darker as it takes to read it on this page, also where the page is tinted with it.
    static func readable(_ v: Int, on page: Int) -> Int {
        let far = contrast(page, 0xFFFFFF) > contrast(page, 0) ? 0xFFFFFF : 0, under = between(page, v, 0.12)
        return (0...20).lazy.map { between(v, far, Double($0) / 20) }.first { contrast($0, under) >= 4.5 } ?? far
    }
    static func color(_ v: Int) -> NSColor { NSColor(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1) }
}
extension QuietWindow {
    func dress() {
        backgroundColor = Look.paper
        appearance = Look.now.night ? NSAppearance(named: .darkAqua) : Look.now.day ? NSAppearance(named: .aqua) : nil
        func again(_ v: NSView) { v.needsDisplay = true; v.needsLayout = true; v.subviews.forEach(again) }
        contentView.map(again)
    }
}

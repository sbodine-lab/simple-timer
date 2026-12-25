import AppKit

/// What a theme does to everything but the timer: the page, the one accent and the air over the town.
/// Classic is a white page with Pip's coral on it. The town keeps its own time of day, and Pip the color you gave them.
struct Look {
    var page = (light: 0xFFFFFF, dark: 0x1E1E1E), accent = 0xFA4761
    /// Words on the accent.
    var word = 0xFFFFFF
    /// Some are dark at noon too.
    var night = false
    /// A breath of this in the sky.
    var air: Int?

    static func of(_ t: Theme) -> Look {
        switch t {
        case .original: Look()
        case .mono: Look(page: (0x141415, 0x141415), accent: 0xEDEDEF, word: 0x141415, night: true, air: 0x77777C)
        case .clay: Look(page: (0xFAF1E8, 0x251D18), accent: 0xC75D3E, air: 0xF0B495)
        case .matcha: Look(page: (0xF4F4E8, 0x1B2019), accent: 0x5D8040, air: 0xC6D8A8)
        case .blossom: Look(page: (0xFDF3F5, 0x251B1F), accent: 0xD4527A, air: 0xF7BFCD)
        case .tide: Look(page: (0x0F2534, 0x0F2534), accent: 0x45BFC6, word: 0x08222D, night: true, air: 0x1F8FA0)
        case .horizon: Look(page: (0xF6F2FA, 0x1D1A2A), accent: 0x6A5FC4, air: 0xE79A86)
        case .aurora: Look(page: (0x0E1530, 0x0E1530), accent: 0x62DDB0, word: 0x06241C, night: true, air: 0x3FB59A)
        case .moon: Look(page: (0x14162E, 0x14162E), accent: 0xEBDCB2, word: 0x1B1C36, night: true, air: 0x5A5FA8)
        case .citrus: Look(page: (0xFFFAEA, 0x221D10), accent: 0xC4680A, air: 0xFFD98A)
        case .melon: Look(page: (0xFFF5F2, 0x251A1B), accent: 0x3C8847, air: 0xFFB3AB)
        case .vinyl: Look(page: (0x1D1A1D, 0x1D1A1D), accent: 0xF0A93C, word: 0x2A1608, night: true, air: 0xB0583F)
        case .retro: Look(page: (0xFBF2DF, 0x231A12), accent: 0x2A7A76, air: 0xF0B25E)
        case .christmas: Look(page: (0xFAF6EE, 0x14231B), accent: 0xBE2733, air: nil)
        }
    }

    /// The one in use, and its colors ready to paint with.
    private(set) static var now = Look()
    private(set) static var accent = color(Look().accent), word = NSColor.white, paper = NSColor.textBackgroundColor
    static var air: NSColor? { now.air.map(color) }

    static func wear(_ t: Theme) {
        let l = of(t)
        now = l
        accent = color(l.accent); word = color(l.word)
        paper = t == .original ? .textBackgroundColor : NSColor(name: nil) { color(Touch.dark($0) ? l.page.dark : l.page.light) }
        for w in NSApp.windows { (w as? QuietWindow)?.dress() }
    }
    static func color(_ v: Int) -> NSColor { NSColor(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1) }
}
extension QuietWindow {
    func dress() {
        backgroundColor = Look.paper
        appearance = Look.now.night ? NSAppearance(named: .darkAqua) : nil
        func again(_ v: NSView) { v.needsDisplay = true; v.needsLayout = true; v.subviews.forEach(again) }
        contentView.map(again)
    }
}

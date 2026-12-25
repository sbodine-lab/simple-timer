import AppKit
import UniformTypeIdentifiers

/// A month to look back on: the town as it stood, with what went into it. It comes by itself once, on the first open of a new month.
/// Nothing on it says who sent it or what the work was, so it can be shown to anyone.
struct Postcard {
    /// Like "2027-03".
    let month: String
    let title: String, year: String
    /// The name over the town, and whether someone gave it.
    let place: String, named: Bool
    let sessions: Int, seconds: Double
    /// The building that got most of the time.
    let most: String
    let wearing: [String]
    fileprivate let things: [TownScene.Thing], best: Int
    let weather: Weather
    fileprivate let stamped: String

    var hours: String { Self.hours(seconds) }
    static func hours(_ seconds: Double) -> String {
        let h = seconds / 3600, m = max(1, Int((seconds / 60).rounded()))
        if m < 60 { return m == 1 ? "1 minute" : "\(m) minutes" }
        let s = String(format: h < 10 ? "%.1f" : "%.0f", h).replacingOccurrences(of: ".0", with: "")
        return s == "1" ? "1 hour" : s + " hours"
    }
    var counted: String { sessions == 1 ? "1 session" : "\(sessions) sessions" }
    var mostly: String { ["home": "Mostly at home", "tower": "Mostly at the office", "school": "Mostly at school", "balloon": "Mostly in the balloon"][most] ?? "Mostly at the " + Game.building(named: most).lowercased() }
    var fileName: String { "\(title) \(year)" }
}

extension Game {
    private static let wore = "postcard.wore", shown = "postcard.month"
    func month(_ date: Date) -> String { String(day(date).prefix(7)) }

    /// The card of a month, if anything was done in it.
    func postcard(_ month: String) -> Postcard? {
        guard let last = sessions.lastIndex(where: { day(of: $0).hasPrefix(month) }) else { return nil }
        let mine = sessions.filter { day(of: $0).hasPrefix(month) }, all = sessions[...last], at = sessions[last].at
        var time: [String: Double] = [:]
        for s in mine { time[s.icon, default: 0] += s.seconds }
        // What it looked like out there when the last one was built, but in good weather. The night of the last day is still that day,
        // so its month and its world are the ones from before midnight.
        let part = day(of: sessions[last]).split(separator: "-").compactMap { Int($0) }
        let noon = calendar.date(from: DateComponents(year: part[0], month: part[1], day: part[2], hour: 12)) ?? at, was = now
        now = { noon }
        defer { now = was }
        var sky = Weather(at, holiday: holiday, world: world) // the world of its month
        sky.rain = false
        let name = DateFormatter()
        name.timeZone = calendar.timeZone
        name.dateFormat = "LLLL"; let title = name.string(from: noon)
        name.dateFormat = "yyyy"; let year = name.string(from: noon)
        name.setLocalizedDateFormatFromTemplate("MMM d"); let stamped = name.string(from: noon)
        let look = (store.dictionary(forKey: Self.wore) as? [String: [String]])?[month]
        return Postcard(month: month, title: title.prefix(1).uppercased() + title.dropFirst(), year: year, place: townNamed ?? "Our \(Self.townSize(all.count))", named: townNamed != nil,
                        sessions: mine.count, seconds: mine.reduce(0) { $0 + $1.seconds }, most: time.max { ($0.value, $1.key) < ($1.value, $0.key) }!.key,
                        wearing: look ?? wearing, things: town(of: all), best: all.count, weather: sky, stamped: stamped)
    }
    var postcardNow: Postcard? { postcard(month(now())) }

    /// Remembers what Pip has on, for the stamp.
    func pose() {
        var all = store.dictionary(forKey: Self.wore) as? [String: [String]] ?? [:]
        let m = month(now()), on = wearing
        guard all[m] != on else { return }
        all[m] = on
        store.set(all.filter { k, _ in k >= m || k == all.keys.filter { $0 < m }.max() }, forKey: Self.wore)
    }
    /// The card of last month, the first time anything is opened in a new one. Asking for it is what makes it old.
    func newPostcard() -> Postcard? {
        let m = month(now()), before = store.string(forKey: Self.shown)
        guard before != m else { return nil }
        store.set(m, forKey: Self.shown)
        guard let before, before < m, let last = monthBefore(m) else { return nil }
        return postcard(last)
    }
    private func monthBefore(_ m: String) -> String? {
        let p = m.split(separator: "-").compactMap { Int($0) }
        guard p.count == 2 else { return nil }
        return p[1] == 1 ? String(format: "%04d-12", p[0] - 1) : String(format: "%04d-%02d", p[0], p[1] - 1)
    }
}

// MARK: Drawing it

extension Postcard {
    static let size = NSSize(width: 400, height: 500)
    /// Dots in the saved picture for each point here: 1600 by 2000.
    static let scale: CGFloat = 4
    private static let ink = NSColor(srgbRed: 0.17, green: 0.19, blue: 0.28, alpha: 1), paper = NSColor(srgbRed: 0.992, green: 0.980, blue: 0.955, alpha: 1)

    func picture(scale: CGFloat = Postcard.scale) -> CGImage? {
        let size = Self.size
        guard let c = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        c.scaleBy(x: scale, y: scale)
        c.interpolationQuality = .high
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
        // The card is paper in dark mode too.
        NSAppearance(named: .aqua)!.performAsCurrentDrawingAppearance { draw(c) }
        return c.makeImage()
    }

    private func draw(_ c: CGContext) {
        let all = CGRect(origin: .zero, size: Self.size)
        Self.paper.setFill(); all.fill()

        // The town, up to a white edge like a printed photo.
        let photo = CGRect(x: 18, y: 200, width: all.width - 36, height: all.height - 218)
        let scene = TownScene(things, best: best, size: photo.size, weather: weather, sign: 58, pip: Icon.fit(150, "card " + wearing.joined(separator: "+")) { Pip.picture(.cheer, wearing) }, rising: nil)
        // On paper it is a picture, not a box to look into: no edge, and square until the photo is cut.
        scene.layer?.cornerRadius = 0
        scene.layer?.sublayers?.filter { $0.zPosition == 1000 }.forEach { $0.removeFromSuperlayer() }
        scene.layoutSubtreeIfNeeded()
        c.saveGState()
        c.addPath(CGPath(roundedRect: photo, cornerWidth: 8, cornerHeight: 8, transform: nil)); c.clip()
        c.translateBy(x: photo.minX, y: photo.minY)
        scene.layer?.render(in: c)
        c.restoreGState()

        /// As large as asked, or a little smaller to fit.
        func font(_ s: String, _ size: CGFloat, _ weight: NSFont.Weight, _ width: CGFloat) -> NSFont {
            var n = size
            while n > 12, NSAttributedString(string: s, attributes: [.font: roundedFont(n, weight)]).size().width > width { n -= 0.5 }
            return roundedFont(n, weight)
        }
        func put(_ s: String, _ font: NSFont, _ color: NSColor, _ x: CGFloat, _ y: CGFloat, width: CGFloat = 400) {
            let p = NSMutableParagraphStyle(); p.lineBreakMode = .byTruncatingTail
            let a = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color, .paragraphStyle: p])
            a.draw(with: NSRect(x: x, y: y, width: width, height: a.size().height), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        }
        // The year is in the postmark, so the sky stays clear.
        put(title, roundedFont(36, .heavy), weather.ink, photo.minX + 17, photo.maxY - 56, width: 250)

        // What went into it, written on lines like an address.
        let left: CGFloat = 26, wide: CGFloat = 208
        put(place, font(place, 22, .bold, wide), Self.ink, left, 149, width: wide + 4)
        for (i, line) in [counted, hours, mostly].enumerated() {
            let y = 104 - CGFloat(i) * 36, room = wide - (i == 2 ? 38 : 0)
            put(line, font(line, 16, .medium, room), Self.ink.withAlphaComponent(0.86), left, y + 5, width: room + 4)
            Self.ink.withAlphaComponent(0.16).setFill()
            CGRect(x: left, y: y, width: wide, height: 1).fill()
            if i == 2 { Icon.small(most).draw(in: NSRect(x: left + wide - 34, y: y + 1, width: 32, height: 32)) }
        }

        let stamp = CGRect(x: all.width - 26 - 112, y: 32, width: 112, height: 138)
        stick(c, stamp)
        mark(c, at: CGPoint(x: stamp.minX + 2, y: stamp.minY + 26))
    }

    /// The stamp: a piece of paper with torn edges, and Pip on it.
    private func stick(_ c: CGContext, _ r: CGRect) {
        let edge = CGMutablePath(), hole: CGFloat = 3.1
        edge.addRect(r)
        func bite(_ from: CGPoint, _ to: CGPoint) {
            let long = hypot(to.x - from.x, to.y - from.y), n = Int((long / 9.3).rounded())
            for i in 0...n {
                let t = CGFloat(i) / CGFloat(n), p = CGPoint(x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t)
                holes.append(CGPath(ellipseIn: CGRect(x: p.x - hole, y: p.y - hole, width: hole * 2, height: hole * 2), transform: nil))
            }
        }
        var holes: [CGPath] = []
        bite(CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY)); bite(CGPoint(x: r.minX, y: r.maxY), CGPoint(x: r.maxX, y: r.maxY))
        bite(CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.minX, y: r.maxY)); bite(CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY))
        let torn = holes.reduce(edge as CGPath) { $0.subtracting($1) }
        c.saveGState()
        c.setShadow(offset: CGSize(width: 0, height: -1.5 * Self.scale), blur: 5 * Self.scale, color: CGColor(srgbRed: 0.2, green: 0.16, blue: 0.1, alpha: 0.28))
        c.addPath(torn); c.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)); c.fillPath()
        c.restoreGState()

        // Pip's own color, as a soft sky behind.
        let inner = r.insetBy(dx: 9, dy: 9), tone = Pip.Tone.allCases.first { wearing.contains("tone-" + $0.rawValue) } ?? .coral
        let own = wearing.contains("gold") ? NSColor(srgbRed: 0.95, green: 0.72, blue: 0.25, alpha: 1) : tone.color
        c.saveGState()
        c.addPath(CGPath(roundedRect: inner, cornerWidth: 3, cornerHeight: 3, transform: nil)); c.clip()
        NSGradient(starting: own.blended(withFraction: 0.60, of: .white)!, ending: own.blended(withFraction: 0.84, of: .white)!)!.draw(in: inner, angle: 90)
        // A hill to sit on.
        c.setFillColor(own.blended(withFraction: 0.42, of: .white)!.cgColor)
        c.fillEllipse(in: CGRect(x: inner.midX - inner.width * 0.95, y: inner.minY - inner.width * 1.52, width: inner.width * 1.9, height: inner.width * 1.9))
        c.restoreGState()
        let side: CGFloat = 92, foot = CGRect(x: inner.midX - 26, y: inner.minY + 15, width: 52, height: 10)
        c.setFillColor(own.blended(withFraction: 0.35, of: .black)!.withAlphaComponent(0.20).cgColor); c.fillEllipse(in: foot)
        Pip.picture(.happy, wearing).draw(in: NSRect(x: inner.midX - side / 2, y: inner.minY + 13, width: side, height: side))
        let word = NSAttributedString(string: "PIP", attributes: [.font: roundedFont(10, .heavy), .foregroundColor: own.blended(withFraction: 0.45, of: .black)!, .kern: 1.6])
        word.draw(at: NSPoint(x: inner.minX + 7, y: inner.maxY - 18))
    }

    /// The postmark over its corner, with the day it was sent.
    private func mark(_ c: CGContext, at p: CGPoint) {
        let color = NSColor(srgbRed: 0.24, green: 0.27, blue: 0.42, alpha: 1), r: CGFloat = 25
        c.saveGState()
        c.setBlendMode(.multiply)
        c.setAlpha(0.62)
        c.translateBy(x: p.x, y: p.y)
        c.rotate(by: -0.16)
        c.setStrokeColor(color.cgColor); c.setLineCap(.round)
        c.setLineWidth(1.5); c.strokeEllipse(in: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
        c.setLineWidth(0.8); c.strokeEllipse(in: CGRect(x: -r + 3.4, y: -r + 3.4, width: r * 2 - 6.8, height: r * 2 - 6.8))
        for i in 0..<4 {
            let y = CGFloat(i) * 7 - 10.5, from = (r * r - y * y).squareRoot() + 3
            c.move(to: CGPoint(x: from, y: y))
            for k in 0..<3 { let x = from + CGFloat(k) * 15; c.addCurve(to: CGPoint(x: x + 15, y: y), control1: CGPoint(x: x + 5, y: y + 4), control2: CGPoint(x: x + 10, y: y - 4)) }
        }
        c.setLineWidth(1.3); c.strokePath()
        for (s, size, y) in [(stamped.uppercased(), 10.0, 0.0), (year, 9.0, -11.0)] {
            let a = NSAttributedString(string: s, attributes: [.font: roundedFont(size, .bold), .foregroundColor: color])
            a.draw(at: NSPoint(x: -a.size().width / 2, y: y - (y == 0 ? 1 : 0)))
        }
        c.restoreGState()
    }

    /// Asks where to, and puts it there. That is the only place it goes.
    func save(over window: NSWindow?, _ done: @escaping (Bool) -> Void) {
        let p = NSSavePanel()
        p.allowedContentTypes = [.png]
        p.nameFieldStringValue = fileName
        p.isExtensionHidden = true
        p.title = "Save Picture"
        if let window { p.level = window.level + 1 }
        NSApp.activate(ignoringOtherApps: true)
        p.begin { answer in
            guard answer == .OK, let url = p.url else { return }
            done(write(to: url))
        }
    }
    @discardableResult
    func write(to url: URL) -> Bool {
        guard let i = picture(), let data = NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:]) else { return false }
        return (try? data.write(to: url)) != nil
    }
}

/// The card on a page.
final class PostcardView: NSView {
    init(_ card: Postcard, width: CGFloat) {
        let high = (width * Postcard.size.height / Postcard.size.width).rounded()
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: high))
        widthAnchor.constraint(equalToConstant: width).isActive = true
        heightAnchor.constraint(equalToConstant: high).isActive = true
        wantsLayer = true
        layer!.masksToBounds = false
        layer!.shadowColor = .black; layer!.shadowOpacity = 0.22; layer!.shadowRadius = 14; layer!.shadowOffset = CGSize(width: 0, height: -5)
        layer!.shadowPath = CGPath(roundedRect: bounds, cornerWidth: 8, cornerHeight: 8, transform: nil)
        let face = CALayer()
        face.frame = bounds
        face.cornerRadius = 8; face.masksToBounds = true
        face.borderWidth = 0.5; face.borderColor = CGColor(gray: 0, alpha: 0.12)
        face.contents = card.picture()
        face.minificationFilter = .trilinear
        layer!.addSublayer(face)
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("Postcard from \(card.place), \(card.title) \(card.year). \(card.counted), \(card.hours). \(card.mostly)")
    }
    required init?(coder: NSCoder) { fatalError() }
    override var mouseDownCanMoveWindow: Bool { true }
}

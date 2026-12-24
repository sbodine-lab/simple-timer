// Draws the app icon. Run: swift make-icon.swift <output folder>
import AppKit

let out = CommandLine.arguments[1]
func c(_ hex: Int, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: a)
}
func shadow(_ color: NSColor, _ blur: CGFloat, _ dy: CGFloat, _ k: CGFloat, _ body: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    let s = NSShadow(); s.shadowColor = color; s.shadowBlurRadius = blur * k; s.shadowOffset = NSSize(width: 0, height: -dy * k); s.set()
    body()
    NSGraphicsContext.restoreGraphicsState()
}
let clock = NSImage(contentsOfFile: "Art/icons/head.png")!
func fill(_ p: NSBezierPath, _ top: NSColor, _ bottom: NSColor) { NSGradient(starting: top, ending: bottom)!.draw(in: p, angle: -90) }

func draw(_ k: CGFloat) { // k = pixels per point of a 1024 canvas; shadows do not scale by themselves
    // White tile
    let tile = NSBezierPath(cgPath: CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 186, cornerHeight: 186, transform: nil))
    shadow(c(0x000000, 0.22), 24, 10, k) { c(0xFFFFFF).setFill(); tile.fill() }
    fill(tile, c(0xFFFFFF), c(0xF1EFEC))

    // Pip from Art/make-icons.py, with a soft shadow under it. A little larger at menu sizes.
    NSGraphicsContext.current?.imageInterpolation = .high
    let side: CGFloat = k < 0.07 ? 800 : 720
    shadow(c(0x96203A, 0.26), 34, 24, k) { clock.draw(in: NSRect(x: 512 - side / 2, y: 512 - side / 2, width: side, height: side)) }
}

for (name, px) in [("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64), ("128x128", 128), ("128x128@2x", 256),
                   ("256x256", 256), ("256x256@2x", 512), ("512x512", 512), ("512x512@2x", 1024)] {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                               isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!.retagging(with: .sRGB)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let k = CGFloat(px) / 1024
    let t = NSAffineTransform(); t.scale(by: k); t.concat()
    draw(k)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/icon_\(name).png"))
}

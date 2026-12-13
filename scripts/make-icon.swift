// Genera Resources/AppIcon.icns.  Uso: xcrun swift scripts/make-icon.swift
import AppKit

func render(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(px) / 1024
    let body = NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s)
    let shape = NSBezierPath(roundedRect: body, xRadius: 186 * s, yRadius: 186 * s)

    // Ombra
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
    shadow.shadowBlurRadius = 22 * s
    shadow.shadowOffset = NSSize(width: 0, height: -10 * s)
    shadow.set()
    NSColor.white.setFill()
    shape.fill()
    NSGraphicsContext.restoreGraphicsState()

    // Sfondo bianco con leggero gradiente
    NSGradient(starting: NSColor(white: 1.0, alpha: 1), ending: NSColor(white: 0.93, alpha: 1))!
        .draw(in: shape, angle: -90)

    // "Finestra" Quick Entry
    let card = NSRect(x: 190 * s, y: 330 * s, width: 644 * s, height: 360 * s)
    let cardPath = NSBezierPath(roundedRect: card, xRadius: 60 * s, yRadius: 60 * s)
    NSGraphicsContext.saveGraphicsState()
    let sh2 = NSShadow()
    sh2.shadowColor = NSColor.black.withAlphaComponent(0.18)
    sh2.shadowBlurRadius = 30 * s
    sh2.shadowOffset = NSSize(width: 0, height: -12 * s)
    sh2.set()
    NSColor.white.setFill()
    cardPath.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSColor(white: 0.85, alpha: 1).setStroke()
    cardPath.lineWidth = 3 * s
    cardPath.stroke()

    // Cerchio di spunta arancione (stile Promemoria)
    let circle = NSRect(x: 250 * s, y: 540 * s, width: 96 * s, height: 96 * s)
    let orange = NSColor(calibratedRed: 1.0, green: 0.58, blue: 0.0, alpha: 1)
    orange.setStroke()
    let c = NSBezierPath(ovalIn: circle)
    c.lineWidth = 16 * s
    c.stroke()

    // Righe di testo
    NSColor(white: 0.25, alpha: 1).setFill()
    NSBezierPath(roundedRect: NSRect(x: 386 * s, y: 572 * s, width: 380 * s, height: 34 * s), xRadius: 17 * s, yRadius: 17 * s).fill()
    NSColor(white: 0.78, alpha: 1).setFill()
    NSBezierPath(roundedRect: NSRect(x: 386 * s, y: 490 * s, width: 270 * s, height: 26 * s), xRadius: 13 * s, yRadius: 13 * s).fill()
    // Pillole in basso
    let blue = NSColor(calibratedRed: 0.0, green: 0.48, blue: 1.0, alpha: 1)
    NSColor(calibratedRed: 1.0, green: 0.8, blue: 0.0, alpha: 1).setFill()
    NSBezierPath(ovalIn: NSRect(x: 250 * s, y: 388 * s, width: 40 * s, height: 40 * s)).fill()
    blue.setFill()
    NSBezierPath(roundedRect: NSRect(x: 640 * s, y: 386 * s, width: 140 * s, height: 44 * s), xRadius: 22 * s, yRadius: 22 * s).fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let fm = FileManager.default
let iconset = URL(fileURLWithPath: "build/AppIcon.iconset")
try? fm.removeItem(at: iconset)
try fm.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    try render(base).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try render(base * 2).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
try fm.createDirectory(at: URL(fileURLWithPath: "Resources"), withIntermediateDirectories: true)
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", "Resources/AppIcon.icns"]
try p.run()
p.waitUntilExit()
try render(1024).write(to: URL(fileURLWithPath: "Resources/AppIcon-1024.png"))
print("Icona creata: Resources/AppIcon.icns")

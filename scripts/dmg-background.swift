// Disegna lo sfondo della finestra del DMG (normale + Retina in un unico TIFF).
// Uso: swift scripts/dmg-background.swift <cartella di destinazione>
import AppKit

let size = NSSize(width: 680, height: 460)
let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)

let blue = NSColor(srgbRed: 0.36, green: 0.45, blue: 1.0, alpha: 1)
let violet = NSColor(srgbRed: 0.70, green: 0.40, blue: 0.98, alpha: 1)
let ink = NSColor(srgbRed: 0.13, green: 0.12, blue: 0.22, alpha: 1)

func rounded(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
    let font = NSFont.systemFont(ofSize: size, weight: weight)
    return font.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? font
}

/// Testo centrato; `top` è la distanza dal bordo superiore.
func text(_ string: String, top: CGFloat, font: NSFont, color: NSColor) {
    let style = NSMutableParagraphStyle()
    style.alignment = .center
    style.lineSpacing = 2
    let attributed = NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: color, .paragraphStyle: style])
    let height = attributed.boundingRect(with: NSSize(width: size.width - 80, height: 200), options: .usesLineFragmentOrigin).height
    attributed.draw(with: NSRect(x: 40, y: size.height - top - height, width: size.width - 80, height: height), options: .usesLineFragmentOrigin)
}

func draw() {
    // Sfondo chiaro: il Finder scrive i nomi delle icone in nero.
    NSGradient(colors: [
        NSColor(srgbRed: 0.91, green: 0.93, blue: 1.0, alpha: 1),
        NSColor(srgbRed: 0.97, green: 0.96, blue: 1.0, alpha: 1),
        NSColor(srgbRed: 0.95, green: 0.90, blue: 1.0, alpha: 1),
    ])!.draw(in: NSRect(origin: .zero, size: size), angle: -35)

    func glow(_ color: NSColor, _ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) {
        NSGradient(starting: color.withAlphaComponent(0.22), ending: color.withAlphaComponent(0))!
            .draw(fromCenter: NSPoint(x: x, y: y), radius: 0, toCenter: NSPoint(x: x, y: y), radius: radius, options: [])
    }
    glow(blue, 60, size.height - 20, 260)
    glow(violet, size.width - 40, 40, 280)

    text("Gestionale Spese", top: 34, font: rounded(28, .bold), color: ink)
    text("Trascina l'app nella cartella Applicazioni", top: 72, font: rounded(15, .medium), color: ink.withAlphaComponent(0.65))

    // Freccia tra le due icone (centrate a 215 px dall'alto)
    let y = size.height - 215
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: 296, y: y))
    arrow.line(to: NSPoint(x: 380, y: y))
    arrow.move(to: NSPoint(x: 360, y: y + 20))
    arrow.line(to: NSPoint(x: 382, y: y))
    arrow.line(to: NSPoint(x: 360, y: y - 20))
    arrow.lineWidth = 8
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    let context = NSGraphicsContext.current!.cgContext
    context.saveGState()
    context.addPath(arrow.cgPath)
    context.setLineWidth(8)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.replacePathWithStrokedPath()
    context.clip()
    NSGradient(starting: blue, ending: violet)!.draw(in: NSRect(x: 285, y: y - 30, width: 110, height: 60), angle: 0)
    context.restoreGState()

    // Istruzioni per il primo avvio. Restano visibili anche se il Finder mostra la barra dei pannelli (circa 32 px in meno).
    let box = NSBezierPath(roundedRect: NSRect(x: 60, y: 46, width: size.width - 120, height: 74), xRadius: 16, yRadius: 16)
    NSColor.white.withAlphaComponent(0.6).setFill()
    box.fill()
    text("Al primo avvio macOS potrebbe bloccare l'app", top: 352, font: rounded(13, .semibold), color: ink)
    text("Vai in Impostazioni di Sistema › Privacy e sicurezza e premi “Apri comunque”.\nSu macOS 14: clic destro sull'app › Apri.",
         top: 370, font: rounded(12, .regular), color: ink.withAlphaComponent(0.7))
}

for scale in [1, 2] {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale, pixelsHigh: Int(size.height) * scale,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    let name = scale == 1 ? "background.png" : "background@2x.png"
    try rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
}

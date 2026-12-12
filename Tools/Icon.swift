import AppKit

func color(_ hex: Int, _ alpha: Double = 1) -> NSColor {
    NSColor(srgbRed: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255,
            blue: Double(hex & 255) / 255, alpha: alpha)
}

func tile(_ inset: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: NSRect(x: inset, y: inset, width: 1024 - 2*inset, height: 1024 - 2*inset),
                 xRadius: 185, yRadius: 185)
}

func dial(_ from: Double, _ to: Double, _ radius: CGFloat, _ width: CGFloat, _ ink: NSColor) {
    let path = NSBezierPath()
    path.appendArc(withCenter: CGPoint(x: 512, y: 475), radius: radius, startAngle: from, endAngle: to, clockwise: true)
    path.lineCapStyle = .round
    path.lineWidth = width
    ink.setStroke()
    path.stroke()
}

func render(_ size: Int) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let ctx = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx
    ctx.cgContext.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0x000D23, 0.3)
    shadow.shadowBlurRadius = 21 * CGFloat(size) / 1024
    shadow.shadowOffset = .init(width: 0, height: -14 * CGFloat(size) / 1024)
    shadow.set()
    color(0x0B1928).setFill()
    tile(100).fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGradient(starting: color(0x081323), ending: color(0x1E465C))!.draw(in: tile(100), angle: 65)
    let rim = tile(104)
    rim.lineWidth = 6
    color(0xB6F9FF, 0.18).setStroke()
    rim.stroke()
    NSGraphicsContext.saveGraphicsState()
    tile(110).addClip()
    NSGradient(starting: color(0x1FBBB0, 0.24), ending: color(0x1FBBB0, 0))!
        .draw(fromCenter: CGPoint(x: 720, y: 704), radius: 5, toCenter: CGPoint(x: 720, y: 704), radius: 438, options: [])
    NSGraphicsContext.restoreGraphicsState()

    dial(211, -31, 277, 70, color(0x091C2E, 0.88))
    dial(211, 165, 277, 62, color(0x3985BA))
    dial(145, 100, 277, 62, color(0x39BFD6))
    dial(80, 52, 277, 62, color(0x4AE9D4))
    dial(6, -31, 277, 62, color(0x2F6372))
    let point = NSBezierPath(roundedRect: NSRect(x: 708, y: 566, width: 94, height: 94), xRadius: 23, yRadius: 23)
    color(0x9EFFDA).setFill()
    point.fill()
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: 461, y: 525))
    arrow.line(to: NSPoint(x: 642, y: 573))
    arrow.curve(to: NSPoint(x: 665, y: 538), controlPoint1: NSPoint(x: 669, y: 580), controlPoint2: NSPoint(x: 681, y: 560))
    arrow.line(to: NSPoint(x: 551, y: 416))
    arrow.curve(to: NSPoint(x: 461, y: 525), controlPoint1: NSPoint(x: 466, y: 330), controlPoint2: NSPoint(x: 361, y: 481))
    arrow.close()
    NSGradient(starting: color(0xA7F6EE), ending: color(0xF5FFFD))!.draw(in: arrow, angle: 42)
    color(0x12374B).setFill()
    NSBezierPath(ovalIn: NSRect(x: 475, y: 440, width: 52, height: 52)).fill()

    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])!
}

let dest = URL(fileURLWithPath: CommandLine.arguments[1])
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(base)x\(base)" + (scale == 2 ? "@2x" : "") + ".png"
        try render(base * scale).write(to: dest.appendingPathComponent(name))
    }
}

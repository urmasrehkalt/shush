import AppKit

guard CommandLine.arguments.count == 2 else {
    fputs("Usage: render-app-icon.swift OUTPUT.png\n", stderr)
    exit(1)
}

let size = 1024
guard let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: size,
    pixelsHigh: size,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
), let graphics = NSGraphicsContext(bitmapImageRep: bitmap) else {
    fatalError("Could not create icon bitmap")
}

func color(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) -> CGColor {
    NSColor(calibratedRed: red / 255, green: green / 255, blue: blue / 255, alpha: alpha).cgColor
}

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = graphics
let context = graphics.cgContext
context.clear(CGRect(x: 0, y: 0, width: size, height: size))

let tile = CGPath(
    roundedRect: CGRect(x: 72, y: 72, width: 880, height: 880),
    cornerWidth: 202,
    cornerHeight: 202,
    transform: nil
)
context.saveGState()
context.setShadow(offset: CGSize(width: 0, height: -16), blur: 32, color: color(0, 0, 0, 0.35))
context.addPath(tile)
context.setFillColor(color(12, 22, 43))
context.fillPath()
context.restoreGState()

context.saveGState()
context.addPath(tile)
context.clip()
if let gradient = CGGradient(
    colorsSpace: CGColorSpaceCreateDeviceRGB(),
    colors: [color(30, 48, 77), color(9, 16, 34)] as CFArray,
    locations: [0, 1]
) {
    context.drawLinearGradient(
        gradient,
        start: CGPoint(x: 220, y: 910),
        end: CGPoint(x: 820, y: 110),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
}
context.restoreGState()

context.addPath(tile)
context.setStrokeColor(color(116, 147, 190, 0.25))
context.setLineWidth(5)
context.strokePath()

let ivory = color(242, 246, 247)
context.setFillColor(ivory)
context.setStrokeColor(ivory)
context.setLineCap(.round)
context.setLineJoin(.round)
let capsule = CGPath(
    roundedRect: CGRect(x: 430, y: 381, width: 164, height: 326),
    cornerWidth: 82,
    cornerHeight: 82,
    transform: nil
)
context.addPath(capsule)
context.fillPath()

context.setLineWidth(49)
context.move(to: CGPoint(x: 347, y: 517))
context.addLine(to: CGPoint(x: 347, y: 413))
context.addCurve(to: CGPoint(x: 512, y: 249), control1: CGPoint(x: 347, y: 322), control2: CGPoint(x: 418, y: 249))
context.addCurve(to: CGPoint(x: 677, y: 413), control1: CGPoint(x: 606, y: 249), control2: CGPoint(x: 677, y: 322))
context.addLine(to: CGPoint(x: 677, y: 517))
context.strokePath()
context.move(to: CGPoint(x: 512, y: 249))
context.addLine(to: CGPoint(x: 512, y: 181))
context.move(to: CGPoint(x: 405, y: 181))
context.addLine(to: CGPoint(x: 619, y: 181))
context.strokePath()

let coral = color(255, 111, 100)
context.setStrokeColor(coral)
context.setLineWidth(63)
context.addArc(center: CGPoint(x: 512, y: 512), radius: 312, startAngle: 0, endAngle: .pi * 2, clockwise: false)
context.strokePath()
context.setLineWidth(71)
context.move(to: CGPoint(x: 292, y: 732))
context.addLine(to: CGPoint(x: 732, y: 292))
context.strokePath()

NSGraphicsContext.restoreGraphicsState()
guard let png = bitmap.representation(using: .png, properties: [:]) else {
    fatalError("Could not encode icon PNG")
}
try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))

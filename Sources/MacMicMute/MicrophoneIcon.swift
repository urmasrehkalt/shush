import AppKit

@MainActor
enum MicrophoneIcon {
    static func image(muted: Bool, size: CGFloat = 20) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.saveGState()
            defer { context.restoreGState() }
            context.scaleBy(x: rect.width / 24, y: rect.height / 24)
            context.setFillColor(NSColor.black.cgColor)
            context.setStrokeColor(NSColor.black.cgColor)
            context.setLineCap(.round)
            context.setLineJoin(.round)

            let capsule = CGPath(
                roundedRect: CGRect(x: 9, y: 8.7, width: 6, height: 12.3),
                cornerWidth: 3,
                cornerHeight: 3,
                transform: nil
            )
            context.addPath(capsule)
            context.fillPath()

            context.setLineWidth(2.1)
            context.move(to: CGPoint(x: 5.7, y: 13))
            context.addLine(to: CGPoint(x: 5.7, y: 11.2))
            context.addCurve(to: CGPoint(x: 12, y: 4.8), control1: CGPoint(x: 5.7, y: 7.6), control2: CGPoint(x: 8.2, y: 4.8))
            context.addCurve(to: CGPoint(x: 18.3, y: 11.2), control1: CGPoint(x: 15.8, y: 4.8), control2: CGPoint(x: 18.3, y: 7.6))
            context.addLine(to: CGPoint(x: 18.3, y: 13))
            context.strokePath()
            context.move(to: CGPoint(x: 12, y: 4.8))
            context.addLine(to: CGPoint(x: 12, y: 2))
            context.move(to: CGPoint(x: 8.8, y: 2))
            context.addLine(to: CGPoint(x: 15.2, y: 2))
            context.strokePath()

            if muted {
                context.setLineWidth(2.1)
                context.addArc(center: CGPoint(x: 12, y: 12), radius: 10.3, startAngle: 0, endAngle: .pi * 2, clockwise: false)
                context.strokePath()
                context.setLineWidth(2.5)
                context.move(to: CGPoint(x: 4.7, y: 19.3))
                context.addLine(to: CGPoint(x: 19.3, y: 4.7))
                context.strokePath()
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}

import CoreGraphics

public struct BadgePlacement: Equatable, Sendable {
    public let horizontal: Double
    public let vertical: Double

    public init(horizontal: Double, vertical: Double) {
        self.horizontal = Self.unit(horizontal)
        self.vertical = Self.unit(vertical)
    }

    public init(origin: CGPoint, visibleFrame: CGRect, badgeSize: CGSize) {
        let travelX = max(0, visibleFrame.width - badgeSize.width)
        let travelY = max(0, visibleFrame.height - badgeSize.height)
        self.init(
            horizontal: travelX > 0 ? Double((origin.x - visibleFrame.minX) / travelX) : 0,
            vertical: travelY > 0 ? Double((origin.y - visibleFrame.minY) / travelY) : 0
        )
    }

    public func origin(in visibleFrame: CGRect, badgeSize: CGSize) -> CGPoint {
        CGPoint(
            x: visibleFrame.minX + CGFloat(horizontal) * max(0, visibleFrame.width - badgeSize.width),
            y: visibleFrame.minY + CGFloat(vertical) * max(0, visibleFrame.height - badgeSize.height)
        )
    }

    public static func clampedOrigin(_ origin: CGPoint, in visibleFrame: CGRect, badgeSize: CGSize) -> CGPoint {
        CGPoint(
            x: min(max(origin.x, visibleFrame.minX), max(visibleFrame.minX, visibleFrame.maxX - badgeSize.width)),
            y: min(max(origin.y, visibleFrame.minY), max(visibleFrame.minY, visibleFrame.maxY - badgeSize.height))
        )
    }

    public static func draggedOrigin(
        currentOrigin: CGPoint,
        anchorInWindow: CGPoint,
        pointerInWindow: CGPoint,
        visibleFrame: CGRect,
        badgeSize: CGSize
    ) -> CGPoint {
        clampedOrigin(
            CGPoint(
                x: currentOrigin.x + pointerInWindow.x - anchorInWindow.x,
                y: currentOrigin.y + pointerInWindow.y - anchorInWindow.y
            ),
            in: visibleFrame,
            badgeSize: badgeSize
        )
    }

    private static func unit(_ value: Double) -> Double {
        value.isFinite ? min(max(value, 0), 1) : 0
    }
}

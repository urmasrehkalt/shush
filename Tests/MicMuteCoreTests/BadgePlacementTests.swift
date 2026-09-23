import CoreGraphics
import Foundation
import Testing
@testable import MicMuteCore

struct BadgePlacementTests {
    private let badgeSize = CGSize(width: 220, height: 42)

    @Test func draggedPositionIsClampedWithinVisibleDisplay() {
        let display = CGRect(x: -1440, y: 0, width: 1440, height: 900)
        #expect(BadgePlacement.clampedOrigin(
            CGPoint(x: -2000, y: 1200), in: display, badgeSize: badgeSize
        ) == CGPoint(x: -1440, y: 858))
        #expect(BadgePlacement.clampedOrigin(
            CGPoint(x: 30, y: -50), in: display, badgeSize: badgeSize
        ) == CGPoint(x: -220, y: 0))
    }

    @Test func savedRelativePositionSurvivesDisplayResize() {
        let first = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let placement = BadgePlacement(origin: CGPoint(x: 390, y: 379), visibleFrame: first, badgeSize: badgeSize)
        #expect(placement.horizontal == 0.5)
        #expect(placement.vertical == 0.5)

        let resized = CGRect(x: 1000, y: -200, width: 800, height: 600)
        #expect(placement.origin(in: resized, badgeSize: badgeSize) == CGPoint(x: 1290, y: 79))
    }

    @Test func invalidSavedFractionsStayOnScreen() {
        let placement = BadgePlacement(horizontal: .infinity, vertical: -2)
        #expect(placement.horizontal == 0)
        #expect(placement.vertical == 0)
    }

    @Test func placementIsRestoredForTheSameDisplay() throws {
        let suite = "Shush.BadgePlacementTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let placement = BadgePlacement(horizontal: 0.25, vertical: 0.75)

        BadgePlacementStore(defaults: defaults).save(placement, displayID: "42")

        let restored = BadgePlacementStore(defaults: defaults)
        #expect(restored.load(displayID: "42") == placement)
        #expect(restored.load(displayID: "43") == nil)
    }

    @Test func dragUsesMovementWithinWindow() {
        let display = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let origin = BadgePlacement.draggedOrigin(
            currentOrigin: CGPoint(x: 700, y: 700),
            anchorInWindow: CGPoint(x: 90, y: 22),
            pointerInWindow: CGPoint(x: 25, y: 14.5),
            visibleFrame: display,
            badgeSize: badgeSize
        )
        #expect(origin == CGPoint(x: 635, y: 692.5))
    }
}

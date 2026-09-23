import AppKit
import Testing
@testable import MacMicMute
import MicMuteCore

@MainActor
struct BadgePanelLayoutTests {
    @Test(arguments: [MicrophoneSnapshot.State.muted, .unavailable])
    func iconAndTextAreCenteredAsOneGroup(state: MicrophoneSnapshot.State) throws {
        let panel = BadgePanel()
        defer { panel.close() }
        panel.update(OnScreenBadgePresentation(snapshot: .init(
            intentToMute: true,
            state: state,
            deviceNames: ["Test microphone"],
            failures: state == .unavailable ? ["Unsupported"] : []
        )))

        let root = try #require(panel.contentView)
        root.layoutSubtreeIfNeeded()
        let views = descendants(of: root)
        let icon = try #require(views.first { $0 is NSImageView })
        let label = try #require(views.first { $0 is NSTextField })
        let iconHost = try #require(icon.superview)
        let labelHost = try #require(label.superview)
        let iconBounds = iconHost.convert(icon.alignmentRect(forFrame: icon.frame), to: root)
        let labelBounds = labelHost.convert(label.alignmentRect(forFrame: label.frame), to: root)
        let group = iconBounds.union(labelBounds)
        #expect(abs(group.midX - root.bounds.midX) <= 1)
    }

    private func descendants(of view: NSView) -> [NSView] {
        view.subviews.flatMap { [$0] + descendants(of: $0) }
    }
}

import AppKit
import MicMuteCore

@MainActor
final class OnScreenBadge {
    private var panels: [BadgePanel] = []
    private var screenFrames: [NSRect] = []

    func update(_ presentation: OnScreenBadgePresentation) {
        guard presentation.isVisible else {
            panels.forEach { $0.close() }
            panels.removeAll()
            screenFrames.removeAll()
            return
        }

        let screens = NSScreen.screens
        let frames = screens.map(\.frame)
        if frames != screenFrames {
            panels.forEach { $0.close() }
            panels = screens.map { _ in BadgePanel() }
            screenFrames = frames
        }

        for (panel, screen) in zip(panels, screens) {
            panel.update(presentation)
            let visibleFrame = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(
                x: visibleFrame.maxX - panel.frame.width - 18,
                y: visibleFrame.maxY - panel.frame.height - 18
            ))
            if !panel.isVisible { panel.orderFrontRegardless() }
        }
    }
}

@MainActor
private final class BadgePanel: NSPanel {
    private let symbol = NSImageView()
    private let label = NSTextField(labelWithString: "")

    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 198, height: 42),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .canJoinAllApplications, .stationary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        ignoresMouseEvents = true
        hidesOnDeactivate = false
        canHide = false
        isReleasedWhenClosed = false

        let background = NSView()
        background.wantsLayer = true
        background.layer?.backgroundColor = NSColor(calibratedWhite: 0.1, alpha: 0.82).cgColor
        background.layer?.cornerRadius = 12
        background.layer?.borderColor = NSColor.white.withAlphaComponent(0.18).cgColor
        background.layer?.borderWidth = 1
        background.layer?.masksToBounds = true
        contentView = background

        symbol.imageScaling = .scaleProportionallyDown
        symbol.symbolConfiguration = .init(pointSize: 17, weight: .semibold)
        label.font = .systemFont(ofSize: 11, weight: .semibold)
        label.textColor = .white
        label.lineBreakMode = .byTruncatingTail

        let stack = NSStackView(views: [symbol, label])
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 9
        stack.translatesAutoresizingMaskIntoConstraints = false
        background.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: background.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: background.trailingAnchor, constant: -14),
            stack.centerYAnchor.constraint(equalTo: background.centerYAnchor),
            symbol.widthAnchor.constraint(equalToConstant: 19),
            symbol.heightAnchor.constraint(equalToConstant: 19),
        ])
    }

    func update(_ presentation: OnScreenBadgePresentation) {
        symbol.image = NSImage(systemSymbolName: presentation.symbolName, accessibilityDescription: presentation.title)
        symbol.contentTintColor = presentation.isWarning ? .systemOrange : .systemRed
        label.stringValue = presentation.title
    }
}

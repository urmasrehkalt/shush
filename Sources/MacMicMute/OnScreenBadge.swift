import AppKit
import MicMuteCore

@MainActor
final class OnScreenBadge {
    private let placementStore = BadgePlacementStore()
    private var panels: [BadgePanel] = []
    private var screenFrames: [NSRect] = []
    private var screenIDs: [String] = []
    private var placements: [String: BadgePlacement] = [:]

    func update(_ presentation: OnScreenBadgePresentation) {
        guard presentation.isVisible else {
            panels.forEach { $0.close() }
            panels.removeAll()
            screenFrames.removeAll()
            screenIDs.removeAll()
            return
        }

        let screens = NSScreen.screens
        let frames = screens.map(\.frame)
        let ids = screens.enumerated().map { index, screen in
            (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)
                .map { String($0.uint32Value) } ?? "screen-\(index)"
        }
        if frames != screenFrames || ids != screenIDs {
            panels.forEach { $0.close() }
            panels = screens.map { _ in BadgePanel() }
            screenFrames = frames
            screenIDs = ids
        }

        for (index, screen) in screens.enumerated() {
            let panel = panels[index]
            let displayID = ids[index]
            let visibleFrame = screen.visibleFrame
            panel.update(presentation)
            panel.dragBounds = visibleFrame
            panel.onMoved = { [weak self, weak panel] origin, bounds in
                guard let panel else { return }
                let placement = BadgePlacement(origin: origin, visibleFrame: bounds, badgeSize: panel.frame.size)
                self?.placements[displayID] = placement
                self?.placementStore.save(placement, displayID: displayID)
            }

            if !panel.isDragging {
                let placement = placements[displayID] ?? placementStore.load(displayID: displayID)
                if let placement { placements[displayID] = placement }
                let origin = placement?.origin(in: visibleFrame, badgeSize: panel.frame.size)
                    ?? NSPoint(x: visibleFrame.maxX - panel.frame.width - 18,
                               y: visibleFrame.maxY - panel.frame.height - 18)
                panel.setFrameOrigin(BadgePlacement.clampedOrigin(origin, in: visibleFrame, badgeSize: panel.frame.size))
            }
            if !panel.isVisible { panel.orderFrontRegardless() }
        }
    }
}

@MainActor
private final class BadgePanel: NSPanel {
    private let background = BadgeDragView()
    private let symbol = NSImageView()
    private let label = NSTextField(labelWithString: "")

    var dragBounds: NSRect {
        get { background.dragBounds }
        set { background.dragBounds = newValue }
    }
    var isDragging: Bool { background.isDragging }
    var onMoved: ((NSPoint, NSRect) -> Void)? {
        didSet { background.onMoved = onMoved }
    }

    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 220, height: 42),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .canJoinAllApplications, .stationary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        ignoresMouseEvents = false
        hidesOnDeactivate = false
        canHide = false
        isReleasedWhenClosed = false

        background.wantsLayer = true
        background.layer?.backgroundColor = NSColor(calibratedWhite: 0.1, alpha: 0.82).cgColor
        background.layer?.cornerRadius = 12
        background.layer?.borderColor = NSColor.white.withAlphaComponent(0.18).cgColor
        background.layer?.borderWidth = 1
        background.layer?.masksToBounds = true
        background.toolTip = "Drag to move microphone indicator"
        contentView = background

        symbol.imageScaling = .scaleProportionallyDown
        symbol.symbolConfiguration = .init(pointSize: 17, weight: .semibold)
        label.font = .systemFont(ofSize: 11, weight: .semibold)
        label.textColor = .white
        label.alignment = .center
        label.lineBreakMode = .byTruncatingTail

        symbol.translatesAutoresizingMaskIntoConstraints = false
        label.translatesAutoresizingMaskIntoConstraints = false
        background.addSubview(symbol)
        background.addSubview(label)
        NSLayoutConstraint.activate([
            symbol.leadingAnchor.constraint(equalTo: background.leadingAnchor, constant: 14),
            symbol.centerYAnchor.constraint(equalTo: background.centerYAnchor),
            symbol.widthAnchor.constraint(equalToConstant: 19),
            symbol.heightAnchor.constraint(equalToConstant: 19),
            label.centerXAnchor.constraint(equalTo: background.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: background.centerYAnchor),
            label.leadingAnchor.constraint(greaterThanOrEqualTo: symbol.trailingAnchor, constant: 8),
            label.trailingAnchor.constraint(lessThanOrEqualTo: background.trailingAnchor, constant: -12),
        ])
    }

    func update(_ presentation: OnScreenBadgePresentation) {
        symbol.image = presentation.isWarning
            ? NSImage(systemSymbolName: presentation.symbolName, accessibilityDescription: presentation.title)
            : MicrophoneIcon.image(muted: presentation.usesProhibitionMark)
        symbol.contentTintColor = presentation.isWarning ? .systemOrange : .systemRed
        label.stringValue = presentation.title
    }
}

@MainActor
private final class BadgeDragView: NSView {
    var dragBounds = NSRect.zero
    var onMoved: ((NSPoint, NSRect) -> Void)?
    private(set) var isDragging = false
    private var anchorInWindow = NSPoint.zero

    override func hitTest(_ point: NSPoint) -> NSView? { self }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
    }

    override func mouseDown(with event: NSEvent) {
        guard window != nil else { return }
        anchorInWindow = event.locationInWindow
        isDragging = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard isDragging, let window else { return }
        window.setFrameOrigin(BadgePlacement.draggedOrigin(
            currentOrigin: window.frame.origin,
            anchorInWindow: anchorInWindow,
            pointerInWindow: event.locationInWindow,
            visibleFrame: dragBounds,
            badgeSize: window.frame.size
        ))
    }

    override func mouseUp(with event: NSEvent) {
        defer { isDragging = false }
        guard isDragging, let window else { return }
        onMoved?(window.frame.origin, dragBounds)
    }
}

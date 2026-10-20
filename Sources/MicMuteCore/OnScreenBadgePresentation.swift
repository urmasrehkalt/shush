public struct OnScreenBadgePresentation: Equatable, Sendable {
    public let isVisible: Bool
    public let symbolName: String
    public let usesProhibitionMark: Bool
    public let title: String
    public let isWarning: Bool

    public init(snapshot: MicrophoneSnapshot) {
        let isMutedOutsideShush = !snapshot.mutedOutsideShush.isEmpty
        isVisible = snapshot.intentToMute || isMutedOutsideShush
        isWarning = snapshot.state != .muted
        symbolName = "mic.fill"
        usesProhibitionMark = isVisible
        if isMutedOutsideShush {
            title = "MIC MUTED OUTSIDE SHUSH"
        } else if isWarning {
            title = "MUTE UNAVAILABLE"
        } else {
            title = "MIC MUTED"
        }
    }
}

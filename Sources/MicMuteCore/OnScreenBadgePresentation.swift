public struct OnScreenBadgePresentation: Equatable, Sendable {
    public let isVisible: Bool
    public let symbolName: String
    public let usesProhibitionMark: Bool
    public let title: String
    public let isWarning: Bool

    public init(snapshot: MicrophoneSnapshot) {
        isVisible = snapshot.intentToMute
        isWarning = snapshot.state != .muted
        symbolName = "mic.fill"
        usesProhibitionMark = snapshot.intentToMute
        if isWarning {
            title = "MUTE UNAVAILABLE"
        } else {
            title = "MIC MUTED"
        }
    }
}

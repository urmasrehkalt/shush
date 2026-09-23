public struct OnScreenBadgePresentation: Equatable, Sendable {
    public let isVisible: Bool
    public let symbolName: String
    public let usesProhibitionMark: Bool
    public let title: String
    public let isWarning: Bool

    public init(snapshot: MicrophoneSnapshot) {
        isVisible = snapshot.intentToMute
        isWarning = snapshot.state != .muted
        if isWarning {
            symbolName = "exclamationmark.triangle.fill"
            usesProhibitionMark = false
            title = "MUTE UNAVAILABLE"
        } else {
            symbolName = "mic.fill"
            usesProhibitionMark = true
            title = "MIC MUTED"
        }
    }
}

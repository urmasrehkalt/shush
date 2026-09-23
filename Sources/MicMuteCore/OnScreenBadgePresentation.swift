public struct OnScreenBadgePresentation: Equatable, Sendable {
    public let isVisible: Bool
    public let symbolName: String
    public let title: String
    public let isWarning: Bool

    public init(snapshot: MicrophoneSnapshot) {
        isVisible = snapshot.intentToMute
        isWarning = snapshot.state != .muted
        if isWarning {
            symbolName = "exclamationmark.triangle.fill"
            title = "MUTE UNAVAILABLE"
        } else {
            symbolName = "mic.slash.fill"
            title = "MIC MUTED"
        }
    }
}

public struct MenuBarPresentation: Equatable, Sendable {
    public let symbolName: String
    public let usesProhibitionMark: Bool
    public let tooltip: String
    public let actionTitle: String

    public init(snapshot: MicrophoneSnapshot) {
        actionTitle = snapshot.intentToMute ? "Unmute microphone" : "Mute microphone"
        switch snapshot.state {
        case .muted:
            symbolName = "mic.fill"
            usesProhibitionMark = true
            tooltip = "Microphone muted"
        case .unmuted:
            symbolName = "mic.fill"
            usesProhibitionMark = false
            tooltip = "Microphone on"
        case .unavailable:
            symbolName = "exclamationmark.triangle.fill"
            usesProhibitionMark = false
            tooltip = "Microphone mute unavailable"
        }
    }
}

public struct MenuBarPresentation: Equatable, Sendable {
    public let symbolName: String
    public let usesProhibitionMark: Bool
    public let isWarning: Bool
    public let tooltip: String
    public let actionTitle: String

    public init(snapshot: MicrophoneSnapshot) {
        actionTitle = snapshot.intentToMute ? "Unmute microphone" : "Mute microphone"
        symbolName = "mic.fill"
        usesProhibitionMark = snapshot.intentToMute
        isWarning = snapshot.state == .unavailable
        switch snapshot.state {
        case .muted:
            tooltip = "Microphone muted"
        case .unmuted:
            tooltip = "Microphone on"
        case .unavailable:
            tooltip = "Microphone mute unavailable"
        }
    }
}

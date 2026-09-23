public struct MenuBarPresentation: Equatable, Sendable {
    public let symbolName: String
    public let tooltip: String
    public let actionTitle: String

    public init(snapshot: MicrophoneSnapshot) {
        actionTitle = snapshot.intentToMute ? "Unmute microphone" : "Mute microphone"
        switch snapshot.state {
        case .muted:
            symbolName = "mic.slash.fill"
            tooltip = "Microphone muted"
        case .unmuted:
            symbolName = "mic.fill"
            tooltip = "Microphone on"
        case .unavailable:
            symbolName = "exclamationmark.triangle.fill"
            tooltip = "Microphone mute unavailable"
        }
    }
}

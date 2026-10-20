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
        isWarning = snapshot.state == .unavailable || !snapshot.mutedOutsideShush.isEmpty
        switch snapshot.state {
        case .muted:
            tooltip = "Microphone muted"
        case .unmuted where !snapshot.mutedOutsideShush.isEmpty:
            tooltip = "Muted outside Shush: \(snapshot.mutedOutsideShush.map(\.name).joined(separator: ", "))"
        case .unmuted:
            tooltip = "Microphone on"
        case .unavailable:
            tooltip = "Microphone mute unavailable"
        }
    }
}

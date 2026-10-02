/// A saved input control value: a mute flag or a scalar volume.
public enum InputControlValue: Equatable, Sendable {
    case mute(UInt32)
    case volume(Float32)

    /// The value written when Shush mutes this control.
    public var muted: InputControlValue {
        switch self {
        case .mute: .mute(1)
        case .volume: .volume(0)
        }
    }

    public var isMuted: Bool {
        switch self {
        case .mute(let value): value != 0
        case .volume(let value): value <= 0.0001
        }
    }

    /// The value written when Shush unmutes a control that held `self` before it was muted.
    /// Never muted: a control that was already muted when Shush took over is cleared, or unmute could never succeed.
    public var restored: InputControlValue {
        switch self {
        case .mute: .mute(0)
        case .volume: isMuted ? .volume(1) : self
        }
    }
}

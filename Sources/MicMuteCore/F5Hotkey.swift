public struct F5Hotkey {
    public enum Event: Sendable {
        case pressed
        case released
    }

    public static let signature: UInt32 = 0x53687573 // "Shus"
    public static let identifier: UInt32 = 5

    private var isPressed = false
    private let identifier: UInt32

    public init(identifier: UInt32 = Self.identifier) {
        self.identifier = identifier
    }

    public mutating func shouldToggle(event: Event, signature: UInt32, identifier: UInt32) -> Bool {
        guard signature == Self.signature, identifier == self.identifier else { return false }
        switch event {
        case .pressed:
            guard !isPressed else { return false }
            isPressed = true
            return true
        case .released:
            isPressed = false
            return false
        }
    }

    // Keep the existing key-event predicate available to callers of MicMuteCore.
    public static func shouldToggle(keyCode: Int64, isRepeat: Bool, hasOtherModifiers: Bool) -> Bool {
        keyCode == 96 && !isRepeat && !hasOtherModifiers
    }
}

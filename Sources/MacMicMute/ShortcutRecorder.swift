import AppKit
import Carbon
import MicMuteCore

@MainActor
final class ShortcutRecorder: NSView {
    private let prompt = NSTextField(labelWithString: "Press your shortcut")
    var onCapture: ((KeyboardShortcut) -> Void)?
    var onCancel: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        prompt.alignment = .center
        prompt.font = .systemFont(ofSize: 16, weight: .medium)
        prompt.frame = bounds
        prompt.autoresizingMask = [.width, .height]
        addSubview(prompt)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == UInt16(kVK_Escape) {
            onCancel?()
            return
        }
        guard let shortcut = Self.shortcut(from: event) else {
            prompt.stringValue = "Use ⌘, ⌃, or ⌥ with a key"
            return
        }
        prompt.stringValue = shortcut.displayName
        onCapture?(shortcut)
    }

    static func shortcut(from event: NSEvent) -> KeyboardShortcut? {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        var modifiers: KeyboardShortcut.Modifiers = []
        if flags.contains(.command) { modifiers.insert(.command) }
        if flags.contains(.control) { modifiers.insert(.control) }
        if flags.contains(.option) { modifiers.insert(.option) }
        if flags.contains(.shift) { modifiers.insert(.shift) }

        let keyCode = UInt32(event.keyCode)
        let label: String
        if let functionKey = functionKeyLabel(for: keyCode) {
            label = functionKey
        } else {
            switch keyCode {
            case UInt32(kVK_Space): label = "Space"
            case UInt32(kVK_Return): label = "Return"
            case UInt32(kVK_Tab): label = "Tab"
            case UInt32(kVK_LeftArrow): label = "←"
            case UInt32(kVK_RightArrow): label = "→"
            case UInt32(kVK_UpArrow): label = "↑"
            case UInt32(kVK_DownArrow): label = "↓"
            default:
                guard let character = event.charactersIgnoringModifiers?.uppercased(),
                      character.count == 1,
                      character.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) })
                else { return nil }
                label = character
            }
        }
        let shortcut = KeyboardShortcut(keyCode: keyCode, modifiers: modifiers, keyLabel: label)
        return shortcut.isValid ? shortcut : nil
    }

    private static func functionKeyLabel(for keyCode: UInt32) -> String? {
        let keys: [(UInt32, String)] = [
            (UInt32(kVK_F1), "F1"), (UInt32(kVK_F2), "F2"), (UInt32(kVK_F3), "F3"),
            (UInt32(kVK_F4), "F4"), (UInt32(kVK_F5), "F5"), (UInt32(kVK_F6), "F6"),
            (UInt32(kVK_F7), "F7"), (UInt32(kVK_F8), "F8"), (UInt32(kVK_F9), "F9"),
            (UInt32(kVK_F10), "F10"), (UInt32(kVK_F11), "F11"), (UInt32(kVK_F12), "F12"),
        ]
        return keys.first(where: { $0.0 == keyCode })?.1
    }
}

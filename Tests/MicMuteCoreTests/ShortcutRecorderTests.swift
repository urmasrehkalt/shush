import AppKit
import Carbon
import MicMuteCore
import Testing
@testable import MacMicMute

@MainActor
struct ShortcutRecorderTests {
    @Test func capturesModifierCombinationAndRejectsPlainLetter() {
        let modified = event(keyCode: 46, flags: [.control, .option], characters: "m")
        let plain = event(keyCode: 46, flags: [], characters: "m")

        #expect(ShortcutRecorder.shortcut(from: modified)?.displayName == "⌃⌥M")
        #expect(ShortcutRecorder.shortcut(from: plain) == nil)
    }

    @Test func keepsF5AsValidPlainFunctionKey() {
        let f5 = event(keyCode: 96, flags: [], characters: "")
        #expect(ShortcutRecorder.shortcut(from: f5)?.displayName == "F5")
    }

    @Test func optionZPresetMatchesRecordedPhysicalKeys() {
        let optionZ = event(keyCode: UInt16(kVK_ANSI_Z), flags: [.option], characters: "z")
        #expect(ShortcutRecorder.shortcut(from: optionZ)?.hasSameKeys(as: .optionZ) == true)
    }

    private func event(keyCode: UInt16, flags: NSEvent.ModifierFlags, characters: String) -> NSEvent {
        NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: flags,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: characters,
            charactersIgnoringModifiers: characters,
            isARepeat: false,
            keyCode: keyCode
        )!
    }
}

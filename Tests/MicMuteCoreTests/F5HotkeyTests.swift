import Testing
@testable import MicMuteCore

struct F5HotkeyTests {
    @Test func registeredHotkeyTogglesOncePerPhysicalPress() {
        var hotkey = F5Hotkey()
        let signature = F5Hotkey.signature
        let identifier = F5Hotkey.identifier

        let first = hotkey.shouldToggle(event: .pressed, signature: signature, identifier: identifier)
        let repeatPress = hotkey.shouldToggle(event: .pressed, signature: signature, identifier: identifier)
        let release = hotkey.shouldToggle(event: .released, signature: signature, identifier: identifier)
        let second = hotkey.shouldToggle(event: .pressed, signature: signature, identifier: identifier)
        #expect(first)
        #expect(!repeatPress)
        #expect(!release)
        #expect(second)
    }

    @Test func otherRegisteredHotkeysDoNotToggle() {
        var hotkey = F5Hotkey()
        let otherSignature = hotkey.shouldToggle(event: .pressed, signature: 0, identifier: F5Hotkey.identifier)
        let otherIdentifier = hotkey.shouldToggle(event: .pressed, signature: F5Hotkey.signature, identifier: 0)
        let expected = hotkey.shouldToggle(event: .pressed, signature: F5Hotkey.signature, identifier: F5Hotkey.identifier)
        #expect(!otherSignature)
        #expect(!otherIdentifier)
        #expect(expected)
    }

    @Test func switchedRegistrationIgnoresEventsFromOldIdentifier() {
        var hotkey = F5Hotkey(identifier: 24)
        let old = hotkey.shouldToggle(event: .pressed, signature: F5Hotkey.signature, identifier: 23)
        let current = hotkey.shouldToggle(event: .pressed, signature: F5Hotkey.signature, identifier: 24)
        #expect(!old)
        #expect(current)
    }

    @Test func onePlainF5PressToggles() {
        #expect(F5Hotkey.shouldToggle(keyCode: 96, isRepeat: false, hasOtherModifiers: false))
    }

    @Test func heldOrModifiedF5DoesNotToggleAgain() {
        #expect(!F5Hotkey.shouldToggle(keyCode: 96, isRepeat: true, hasOtherModifiers: false))
        #expect(!F5Hotkey.shouldToggle(keyCode: 96, isRepeat: false, hasOtherModifiers: true))
        #expect(!F5Hotkey.shouldToggle(keyCode: 97, isRepeat: false, hasOtherModifiers: false))
    }
}

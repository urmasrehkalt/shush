import Testing
@testable import MicMuteCore

struct F5HotkeyTests {
    @Test func onePlainF5PressToggles() {
        #expect(F5Hotkey.shouldToggle(keyCode: 96, isRepeat: false, hasOtherModifiers: false))
    }

    @Test func heldOrModifiedF5DoesNotToggleAgain() {
        #expect(!F5Hotkey.shouldToggle(keyCode: 96, isRepeat: true, hasOtherModifiers: false))
        #expect(!F5Hotkey.shouldToggle(keyCode: 96, isRepeat: false, hasOtherModifiers: true))
        #expect(!F5Hotkey.shouldToggle(keyCode: 97, isRepeat: false, hasOtherModifiers: false))
    }
}

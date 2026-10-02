import Testing
@testable import MicMuteCore

struct InputControlValueTests {
    @Test func unmutedFlagIsRestoredUnmuted() {
        #expect(InputControlValue.mute(0).restored == .mute(0))
    }

    @Test func alreadyMutedFlagIsRestoredUnmuted() {
        #expect(InputControlValue.mute(1).restored == .mute(0))
    }

    @Test func audibleVolumeIsRestoredExactly() {
        #expect(InputControlValue.volume(0.42).restored == .volume(0.42))
    }

    @Test func silentVolumeIsRestoredAudible() {
        #expect(!InputControlValue.volume(0).restored.isMuted)
        #expect(!InputControlValue.volume(0.00005).restored.isMuted)
    }

    @Test func mutedValueIsMuted() {
        #expect(InputControlValue.mute(0).muted.isMuted)
        #expect(InputControlValue.volume(0.8).muted.isMuted)
    }
}

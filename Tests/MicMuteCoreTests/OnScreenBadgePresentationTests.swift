import Testing
@testable import MicMuteCore

struct OnScreenBadgePresentationTests {
    @Test func badgeTracksMuteIntentAndActualResult() {
        let muted = OnScreenBadgePresentation(snapshot: .init(
            intentToMute: true, state: .muted, deviceNames: ["Built-in"], failures: []
        ))
        let failed = OnScreenBadgePresentation(snapshot: .init(
            intentToMute: true, state: .unavailable, deviceNames: ["USB"], failures: ["USB: unsupported"]
        ))
        let noDevice = OnScreenBadgePresentation(snapshot: .init(
            intentToMute: true, state: .unavailable, deviceNames: [], failures: []
        ))
        let unmuted = OnScreenBadgePresentation(snapshot: .init(
            intentToMute: false, state: .unmuted, deviceNames: ["Built-in"], failures: []
        ))
        let restoreFailed = OnScreenBadgePresentation(snapshot: .init(
            intentToMute: false, state: .unavailable, deviceNames: ["USB"], failures: ["USB: restore failed"]
        ))

        #expect(muted.isVisible)
        #expect(muted.symbolName == "mic.fill")
        #expect(muted.usesProhibitionMark)
        #expect(muted.title == "MIC MUTED")
        #expect(!muted.isWarning)
        #expect(failed.isVisible && failed.isWarning)
        #expect(failed.symbolName == "mic.fill")
        #expect(failed.usesProhibitionMark)
        #expect(failed.title == "MUTE UNAVAILABLE")
        #expect(noDevice.isVisible && noDevice.isWarning)
        #expect(noDevice.symbolName == "mic.fill")
        #expect(noDevice.usesProhibitionMark)
        #expect(!unmuted.isVisible)
        #expect(!restoreFailed.isVisible)
    }
}

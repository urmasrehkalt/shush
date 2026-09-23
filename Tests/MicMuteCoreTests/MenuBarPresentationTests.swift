import Testing
@testable import MicMuteCore

struct MenuBarPresentationTests {
    @Test func indicatorTracksActualControlResult() {
        let muted = MenuBarPresentation(snapshot: .init(
            intentToMute: true, state: .muted, deviceNames: ["USB"], failures: []
        ))
        let failed = MenuBarPresentation(snapshot: .init(
            intentToMute: true, state: .unavailable, deviceNames: ["USB"], failures: ["USB: unsupported"]
        ))
        let unmuted = MenuBarPresentation(snapshot: .init(
            intentToMute: false, state: .unmuted, deviceNames: ["USB"], failures: []
        ))

        #expect(muted.symbolName == unmuted.symbolName)
        #expect(muted.usesProhibitionMark)
        #expect(!unmuted.usesProhibitionMark)
        #expect(failed.symbolName == "exclamationmark.triangle.fill")
        #expect(!failed.usesProhibitionMark)
        #expect(failed.actionTitle == "Unmute microphone")
        #expect(unmuted.symbolName == "mic.fill")
    }
}

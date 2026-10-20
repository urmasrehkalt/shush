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
        let restoreFailed = MenuBarPresentation(snapshot: .init(
            intentToMute: false, state: .unavailable, deviceNames: ["USB"], failures: ["USB: restore failed"]
        ))

        #expect(muted.symbolName == unmuted.symbolName)
        #expect(muted.usesProhibitionMark)
        #expect(!unmuted.usesProhibitionMark)
        #expect(failed.symbolName == "mic.fill")
        #expect(failed.usesProhibitionMark)
        #expect(failed.isWarning)
        #expect(failed.tooltip == "Microphone mute unavailable")
        #expect(failed.actionTitle == "Unmute microphone")
        #expect(unmuted.symbolName == "mic.fill")
        #expect(!muted.isWarning)
        #expect(!unmuted.isWarning)
        #expect(restoreFailed.symbolName == "mic.fill")
        #expect(!restoreFailed.usesProhibitionMark)
        #expect(restoreFailed.isWarning)
    }

    @Test func inputMutedOutsideShushWarnsWhileMicrophoneIsOn() {
        let presentation = MenuBarPresentation(snapshot: .init(
            intentToMute: false,
            state: .unmuted,
            deviceNames: ["DJI Mic Mini"],
            failures: [],
            mutedOutsideShush: [.init(id: "dji", name: "DJI Mic Mini", isInputMuted: true)]
        ))

        #expect(presentation.isWarning)
        #expect(!presentation.usesProhibitionMark)
        #expect(presentation.tooltip == "Muted outside Shush: DJI Mic Mini")
        #expect(presentation.actionTitle == "Mute microphone")
    }
}

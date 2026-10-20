import Testing
@testable import MicMuteCore

struct InputMenuPresentationTests {
    @Test func listsInputsOnSeparateRowsWithIndependentStatus() {
        let presentation = InputMenuPresentation(devices: [
            .init(id: "virtual", name: "Virtual", isRunning: nil),
            .init(id: "built-in", name: "Built-in", isRunning: true),
            .init(id: "airpods", name: "AirPods", isDefault: true, isRunning: false),
            .init(id: "usb", name: "USB", isDefault: true, isRunning: true),
        ])

        #expect(presentation.rows == [
            "AirPods (Default)",
            "Built-in (In use)",
            "USB (Default, In use)",
            "Virtual (Activity unknown)",
        ])
    }

    @Test func sameNamedInputsKeepStableOrder() {
        let presentation = InputMenuPresentation(devices: [
            .init(id: "b", name: "USB", isRunning: true),
            .init(id: "a", name: "USB", isDefault: true, isRunning: false),
        ])
        #expect(presentation.rows == ["USB (Default)", "USB (In use)"])
    }

    @Test func onlyRunningInputsReceiveProminentMenuState() {
        let presentation = InputMenuPresentation(devices: [
            .init(id: "default", name: "Default microphone", isDefault: true, isRunning: false),
            .init(id: "active", name: "Recording microphone", isRunning: true),
            .init(id: "unknown", name: "Unknown microphone", isRunning: nil),
        ])

        #expect(presentation.entries.map(\.id) == ["default", "active", "unknown"])
        #expect(presentation.entries.map(\.isInUse) == [false, true, false])
        #expect(presentation.entries[0].title.contains("Default"))
        #expect(presentation.entries[1].title.contains("In use"))
    }

    @Test func marksExcludedInputsAndOffersUnmuteForInputsMutedOutsideShush() {
        let dji = InputDevice(id: "dji", name: "DJI Mic Mini", isRunning: false, isInputMuted: true)
        let presentation = InputMenuPresentation(snapshot: .init(
            intentToMute: false,
            state: .unmuted,
            deviceNames: ["Built-in", "DJI Mic Mini"],
            failures: [],
            devices: [.init(id: "built-in", name: "Built-in", isDefault: true, isRunning: false), dji],
            excludedDeviceIDs: ["dji"],
            mutedOutsideShush: [dji]
        ))

        #expect(presentation.rows == ["Built-in (Default)", "DJI Mic Mini (Excluded, Muted outside Shush)"])
        #expect(presentation.entries.map(\.isControlled) == [true, false])
        #expect(presentation.entries.filter(\.isMutedOutsideShush).map(\.unmuteTitle) == ["Unmute DJI Mic Mini"])
    }
}

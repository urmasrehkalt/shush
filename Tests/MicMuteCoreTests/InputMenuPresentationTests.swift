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
}

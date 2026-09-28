import Testing
@testable import MacMicMute

@MainActor
struct InputActivityTests {
    @Test func incompleteProcessInventoryKeepsUnseenInputsUnknown() {
        let activity = CoreAudioInputDevices.RunningInputs(deviceIDs: [42], isComplete: false)
        #expect(activity.state(for: 42) == true)
        #expect(activity.state(for: 43) == nil)
    }

    @Test func completeProcessInventoryMarksUnseenInputsIdle() {
        let activity = CoreAudioInputDevices.RunningInputs(deviceIDs: [42], isComplete: true)
        #expect(activity.state(for: 42) == true)
        #expect(activity.state(for: 43) == false)
    }
}

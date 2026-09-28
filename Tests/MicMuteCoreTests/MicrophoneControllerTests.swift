import Testing
@testable import MicMuteCore

@MainActor
struct MicrophoneControllerTests {
    @Test func toggleMutesAndRestoresAllConnectedDevices() {
        let hardware = FakeDevices(devices: [
            .init(id: "built-in", name: "Built-in"),
            .init(id: "usb", name: "USB"),
        ])
        let controller = MicrophoneController(devices: hardware)

        controller.toggle()
        #expect(controller.snapshot.state == .muted)
        #expect(hardware.muted == ["built-in", "usb"])

        controller.toggle()
        #expect(controller.snapshot.state == .unmuted)
        #expect(hardware.restored == ["built-in", "usb"])
    }

    @Test func deviceConnectedDuringMuteIsMutedOnRefresh() {
        let hardware = FakeDevices(devices: [.init(id: "built-in", name: "Built-in")])
        let controller = MicrophoneController(devices: hardware)
        controller.toggle()

        hardware.devices.append(.init(id: "usb", name: "USB"))
        controller.refresh()

        #expect(hardware.muted == ["built-in", "built-in", "usb"])
        #expect(controller.snapshot.state == .muted)
    }

    @Test func snapshotRefreshesDefaultAndRunningInputSeparately() {
        let hardware = FakeDevices(devices: [
            .init(id: "built-in", name: "Built-in", isDefault: true, isRunning: false),
            .init(id: "usb", name: "USB", isRunning: true),
        ])
        let controller = MicrophoneController(devices: hardware)
        controller.refresh()
        #expect(controller.snapshot.devices[0].isDefault)
        #expect(controller.snapshot.devices[1].isRunning == true)

        hardware.devices = [
            .init(id: "built-in", name: "Built-in", isRunning: false),
            .init(id: "usb", name: "USB", isDefault: true, isRunning: false),
        ]
        controller.refresh()
        #expect(!controller.snapshot.devices[0].isDefault)
        #expect(controller.snapshot.devices[1].isDefault)
        #expect(controller.snapshot.devices.allSatisfy { $0.isRunning == false })
    }

    @Test func disconnectedDeviceIsRestoredAfterReconnect() {
        let hardware = FakeDevices(devices: [.init(id: "usb", name: "USB")])
        let controller = MicrophoneController(devices: hardware)
        controller.toggle()
        hardware.devices = []
        controller.toggle()
        #expect(controller.hasPendingRestoration)

        hardware.devices = [.init(id: "usb", name: "USB")]
        controller.refresh()

        #expect(hardware.restored == ["usb"])
        #expect(controller.snapshot.state == .unmuted)
        #expect(!controller.hasPendingRestoration)
    }

    @Test func failedMuteNeverReportsMuted() {
        let hardware = FakeDevices(devices: [.init(id: "usb", name: "USB")])
        hardware.failMute.insert("usb")
        let controller = MicrophoneController(devices: hardware)

        controller.toggle()

        #expect(controller.snapshot.state == .unavailable)
        #expect(controller.snapshot.intentToMute)
        #expect(controller.snapshot.failures.count == 1)
    }

    @Test func idleUnsupportedInputWarnsOnlyWhenItBecomesCurrent() {
        let hardware = FakeDevices(devices: [
            .init(id: "built-in", name: "Built-in"),
            .init(id: "virtual", name: "Idle virtual", requiresMuteConfirmation: false),
        ])
        hardware.failMute.insert("virtual")
        let controller = MicrophoneController(devices: hardware)

        controller.toggle()
        #expect(controller.snapshot.state == .muted)
        #expect(controller.snapshot.failures.isEmpty)
        #expect(hardware.muted == ["built-in"])

        hardware.devices[1] = .init(id: "virtual", name: "Active virtual")
        controller.refresh()
        #expect(controller.snapshot.state == .unavailable)
        #expect(controller.snapshot.failures.count == 1)
    }

    @Test func controllableIdleInputIsMutedBeforeItIsSelected() {
        let hardware = FakeDevices(devices: [
            .init(id: "built-in", name: "Built-in"),
            .init(id: "usb", name: "Idle USB", requiresMuteConfirmation: false),
        ])
        let controller = MicrophoneController(devices: hardware)

        controller.toggle()
        #expect(controller.snapshot.state == .muted)
        #expect(hardware.muted == ["built-in", "usb"])
    }

    @Test func onlyIdleInputsCannotConfirmMute() {
        let hardware = FakeDevices(devices: [
            .init(id: "virtual", name: "Idle virtual", requiresMuteConfirmation: false),
        ])
        hardware.failMute.insert("virtual")
        let controller = MicrophoneController(devices: hardware)

        controller.toggle()

        #expect(controller.snapshot.state == .unavailable)
        #expect(controller.snapshot.failures.isEmpty)
    }

    @Test func failedRestoreNeverReportsUnmuted() {
        let hardware = FakeDevices(devices: [.init(id: "usb", name: "USB")])
        let controller = MicrophoneController(devices: hardware)
        controller.toggle()
        hardware.failRestore.insert("usb")

        controller.toggle()

        #expect(controller.snapshot.state == .unavailable)
        #expect(!controller.snapshot.intentToMute)
    }
}

private enum FakeError: Error {
    case unsupported
}

private final class FakeDevices: InputDeviceControlling {
    var devices: [InputDevice]
    var muted: [String] = []
    var restored: [String] = []
    var failMute = Set<String>()
    var failRestore = Set<String>()

    init(devices: [InputDevice]) {
        self.devices = devices
    }

    func connectedDevices() throws -> [InputDevice] { devices }

    func mute(_ device: InputDevice) throws {
        if failMute.contains(device.id) { throw FakeError.unsupported }
        muted.append(device.id)
    }

    func restore(_ device: InputDevice) throws {
        if failRestore.contains(device.id) { throw FakeError.unsupported }
        restored.append(device.id)
    }
}

import Foundation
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

    @Test func exclusionPersistsAndExcludedDeviceIsNeverMuted() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let hardware = FakeDevices(devices: [
            .init(id: "built-in", name: "Built-in"),
            .init(id: "dji", name: "DJI Mic Mini"),
        ])
        MicrophoneController(devices: hardware, exclusionStore: InputExclusionStore(defaults: defaults))
            .setControlled(false, deviceID: "dji")

        let restarted = MicrophoneController(devices: hardware, exclusionStore: InputExclusionStore(defaults: defaults))
        hardware.devices.append(.init(id: "usb", name: "New USB"))
        restarted.toggle()
        restarted.refresh()

        #expect(restarted.snapshot.excludedDeviceIDs == ["dji"])
        #expect(restarted.snapshot.state == .muted)
        #expect(!hardware.muted.contains("dji"))
        #expect(Set(hardware.muted) == ["built-in", "usb"])
    }

    @Test func excludingDeviceMutedByShushRestoresItAndIncludingMutesIt() {
        let hardware = FakeDevices(devices: [
            .init(id: "built-in", name: "Built-in"),
            .init(id: "dji", name: "DJI Mic Mini"),
        ])
        let controller = MicrophoneController(devices: hardware)
        controller.toggle()

        controller.setControlled(false, deviceID: "dji")
        #expect(hardware.restored == ["dji"])
        #expect(controller.snapshot.state == .muted)
        #expect(hardware.device("dji")?.isInputMuted == false)

        controller.setControlled(true, deviceID: "dji")
        #expect(hardware.device("dji")?.isInputMuted == true)
        #expect(controller.snapshot.excludedDeviceIDs.isEmpty)
    }

    @Test func onlyExcludedDefaultInputCannotConfirmMute() {
        let hardware = FakeDevices(devices: [
            .init(id: "dji", name: "DJI Mic Mini", isDefault: true),
            .init(id: "built-in", name: "Idle built-in", requiresMuteConfirmation: false),
        ])
        let controller = MicrophoneController(devices: hardware)
        controller.setControlled(false, deviceID: "dji")

        controller.toggle()

        #expect(controller.snapshot.state == .unavailable)
        #expect(hardware.muted == ["built-in"])
    }

    @Test func leftoverMuteIsReportedWhileUnmutedForControlledAndExcludedInputs() {
        let hardware = FakeDevices(devices: [
            .init(id: "built-in", name: "Built-in", isInputMuted: false),
            .init(id: "dji", name: "DJI Mic Mini", isInputMuted: true),
            .init(id: "usb", name: "USB", isInputMuted: true),
            .init(id: "virtual", name: "Virtual", isInputMuted: nil),
        ])
        let controller = MicrophoneController(devices: hardware)
        controller.setControlled(false, deviceID: "dji")

        #expect(controller.snapshot.mutedOutsideShush.map(\.id) == ["dji", "usb"])
        #expect(controller.snapshot.state == .unmuted)
    }

    @Test func deviceMutedByShushIsNeverReportedAsMutedOutside() {
        let hardware = FakeDevices(devices: [
            .init(id: "built-in", name: "Built-in", isInputMuted: false),
            .init(id: "dji", name: "DJI Mic Mini", isInputMuted: true),
        ])
        let controller = MicrophoneController(devices: hardware)

        controller.toggle()
        #expect(controller.snapshot.mutedOutsideShush.isEmpty)
        controller.refresh()
        #expect(controller.snapshot.mutedOutsideShush.isEmpty)

        controller.toggle()
        #expect(controller.snapshot.mutedOutsideShush.isEmpty)
        controller.refresh()
        #expect(controller.snapshot.mutedOutsideShush.isEmpty)
        #expect(hardware.devices.allSatisfy { $0.isInputMuted == false })
    }

    @Test func unmuteActionClearsLeftoverMuteOnlyWhenChosen() throws {
        let hardware = FakeDevices(devices: [
            .init(id: "built-in", name: "Built-in", isInputMuted: false),
            .init(id: "dji", name: "DJI Mic Mini", isInputMuted: true),
        ])
        let controller = MicrophoneController(devices: hardware)
        controller.refresh()
        controller.refresh()
        #expect(hardware.cleared.isEmpty)
        #expect(controller.snapshot.mutedOutsideShush.map(\.id) == ["dji"])

        try controller.clearOutsideMute(deviceID: "built-in")
        #expect(hardware.cleared.isEmpty)

        try controller.clearOutsideMute(deviceID: "dji")
        #expect(hardware.cleared == ["dji"])
        #expect(hardware.device("dji")?.isInputMuted == false)
        #expect(controller.snapshot.mutedOutsideShush.isEmpty)
    }

    @Test func failedUnmuteActionKeepsReportingLeftoverMute() {
        let hardware = FakeDevices(devices: [.init(id: "dji", name: "DJI Mic Mini", isInputMuted: true)])
        hardware.failClear.insert("dji")
        let controller = MicrophoneController(devices: hardware)
        controller.refresh()

        #expect(throws: FakeError.unsupported) { try controller.clearOutsideMute(deviceID: "dji") }
        #expect(controller.snapshot.mutedOutsideShush.map(\.id) == ["dji"])
    }
}

private enum FakeError: Error {
    case unsupported
}

private final class FakeDevices: InputDeviceControlling {
    var devices: [InputDevice]
    var muted: [String] = []
    var restored: [String] = []
    var cleared: [String] = []
    var failMute = Set<String>()
    var failRestore = Set<String>()
    var failClear = Set<String>()

    init(devices: [InputDevice]) {
        self.devices = devices
    }

    func connectedDevices() throws -> [InputDevice] { devices }

    func mute(_ device: InputDevice) throws {
        if failMute.contains(device.id) { throw FakeError.unsupported }
        muted.append(device.id)
        setInputMuted(true, id: device.id)
    }

    func restore(_ device: InputDevice) throws {
        if failRestore.contains(device.id) { throw FakeError.unsupported }
        restored.append(device.id)
        setInputMuted(false, id: device.id)
    }

    func clearMute(_ device: InputDevice) throws {
        if failClear.contains(device.id) { throw FakeError.unsupported }
        cleared.append(device.id)
        setInputMuted(false, id: device.id)
    }

    func device(_ id: String) -> InputDevice? {
        devices.first { $0.id == id }
    }

    private func setInputMuted(_ isMuted: Bool, id: String) {
        guard let index = devices.firstIndex(where: { $0.id == id }) else { return }
        let device = devices[index]
        devices[index] = InputDevice(
            id: device.id,
            name: device.name,
            isDefault: device.isDefault,
            isRunning: device.isRunning,
            requiresMuteConfirmation: device.requiresMuteConfirmation,
            isInputMuted: isMuted
        )
    }
}

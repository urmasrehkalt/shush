import Foundation

public struct InputDevice: Hashable, Sendable {
    public let id: String
    public let name: String
    public let isDefault: Bool
    /// nil means Core Audio could not report whether the input is currently running.
    public let isRunning: Bool?
    /// True for the default, active, or unclassified input whose mute result must be confirmed.
    public let requiresMuteConfirmation: Bool

    public init(
        id: String,
        name: String,
        isDefault: Bool = false,
        isRunning: Bool? = nil,
        requiresMuteConfirmation: Bool = true
    ) {
        self.id = id
        self.name = name
        self.isDefault = isDefault
        self.isRunning = isRunning
        self.requiresMuteConfirmation = requiresMuteConfirmation
    }
}

@MainActor
public protocol InputDeviceControlling {
    func connectedDevices() throws -> [InputDevice]
    func mute(_ device: InputDevice) throws
    func restore(_ device: InputDevice) throws
}

public struct MicrophoneSnapshot: Equatable, Sendable {
    public enum State: Equatable, Sendable {
        case unmuted
        case muted
        case unavailable
    }

    public let intentToMute: Bool
    public let state: State
    public let deviceNames: [String]
    public let devices: [InputDevice]
    public let failures: [String]

    public init(
        intentToMute: Bool,
        state: State,
        deviceNames: [String],
        failures: [String],
        devices: [InputDevice] = []
    ) {
        self.intentToMute = intentToMute
        self.state = state
        self.deviceNames = deviceNames
        self.devices = devices
        self.failures = failures
    }
}

@MainActor
public final class MicrophoneController {
    private let devices: any InputDeviceControlling
    private var controlledDeviceIDs = Set<String>()
    private var intentToMute = false
    public private(set) var snapshot = MicrophoneSnapshot(
        intentToMute: false,
        state: .unmuted,
        deviceNames: [],
        failures: []
    )
    public var onChange: ((MicrophoneSnapshot) -> Void)?
    public var hasPendingRestoration: Bool { !controlledDeviceIDs.isEmpty }

    public init(devices: any InputDeviceControlling) {
        self.devices = devices
    }

    public func toggle() {
        intentToMute.toggle()
        refresh()
    }

    public func refresh() {
        let connected: [InputDevice]
        do {
            connected = try devices.connectedDevices()
        } catch {
            publish(.init(
                intentToMute: intentToMute,
                state: .unavailable,
                deviceNames: [],
                failures: ["Could not list microphones: \(error.localizedDescription)"]
            ))
            return
        }

        var failures: [String] = []
        for device in connected {
            if intentToMute {
                do {
                    try devices.mute(device)
                    controlledDeviceIDs.insert(device.id)
                } catch {
                    if device.requiresMuteConfirmation {
                        failures.append("\(device.name): \(error.localizedDescription)")
                    }
                }
            } else if !intentToMute && controlledDeviceIDs.contains(device.id) {
                do {
                    try devices.restore(device)
                    controlledDeviceIDs.remove(device.id)
                } catch {
                    failures.append("\(device.name): \(error.localizedDescription)")
                }
            }
        }

        let state: MicrophoneSnapshot.State
        if !failures.isEmpty || (intentToMute && !connected.contains(where: \.requiresMuteConfirmation)) {
            state = .unavailable
        } else if intentToMute {
            state = .muted
        } else {
            state = .unmuted
        }
        publish(.init(
            intentToMute: intentToMute,
            state: state,
            deviceNames: connected.map(\.name),
            failures: failures,
            devices: connected
        ))
    }

    private func publish(_ next: MicrophoneSnapshot) {
        snapshot = next
        onChange?(next)
    }
}

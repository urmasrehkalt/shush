import Foundation

public struct InputDevice: Hashable, Sendable {
    public let id: String
    public let name: String
    public let isDefault: Bool
    /// nil means Core Audio could not report whether the input is currently running.
    public let isRunning: Bool?
    /// True for the default, active, or unclassified input whose mute result must be confirmed.
    public let requiresMuteConfirmation: Bool
    /// Whether the input mute or volume control Shush uses is currently muted; nil when it cannot be read.
    public let isInputMuted: Bool?

    public init(
        id: String,
        name: String,
        isDefault: Bool = false,
        isRunning: Bool? = nil,
        requiresMuteConfirmation: Bool = true,
        isInputMuted: Bool? = nil
    ) {
        self.id = id
        self.name = name
        self.isDefault = isDefault
        self.isRunning = isRunning
        self.requiresMuteConfirmation = requiresMuteConfirmation
        self.isInputMuted = isInputMuted
    }
}

@MainActor
public protocol InputDeviceControlling {
    func connectedDevices() throws -> [InputDevice]
    func mute(_ device: InputDevice) throws
    func restore(_ device: InputDevice) throws
    /// Unmutes an input that Shush did not mute itself.
    func clearMute(_ device: InputDevice) throws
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
    /// Inputs the user chose not to let Shush mute, by device UID.
    public let excludedDeviceIDs: Set<String>
    /// Inputs found muted while Shush is not muting, which Shush did not mute itself.
    public let mutedOutsideShush: [InputDevice]

    public init(
        intentToMute: Bool,
        state: State,
        deviceNames: [String],
        failures: [String],
        devices: [InputDevice] = [],
        excludedDeviceIDs: Set<String> = [],
        mutedOutsideShush: [InputDevice] = []
    ) {
        self.intentToMute = intentToMute
        self.state = state
        self.deviceNames = deviceNames
        self.devices = devices
        self.failures = failures
        self.excludedDeviceIDs = excludedDeviceIDs
        self.mutedOutsideShush = mutedOutsideShush
    }
}

@MainActor
public final class MicrophoneController {
    private let devices: any InputDeviceControlling
    private let exclusionStore: InputExclusionStore?
    private var excludedDeviceIDs: Set<String>
    private var mutedByShushIDs = Set<String>()
    private var intentToMute = false
    public private(set) var snapshot = MicrophoneSnapshot(
        intentToMute: false,
        state: .unmuted,
        deviceNames: [],
        failures: []
    )
    public var onChange: ((MicrophoneSnapshot) -> Void)?
    public var hasPendingRestoration: Bool { !mutedByShushIDs.isEmpty }

    public init(devices: any InputDeviceControlling, exclusionStore: InputExclusionStore? = nil) {
        self.devices = devices
        self.exclusionStore = exclusionStore
        excludedDeviceIDs = exclusionStore?.load() ?? []
    }

    public func toggle() {
        intentToMute.toggle()
        refresh()
    }

    /// Includes or excludes an input from muting; an excluded input Shush has muted is restored.
    public func setControlled(_ isControlled: Bool, deviceID: String) {
        if isControlled {
            excludedDeviceIDs.remove(deviceID)
        } else {
            excludedDeviceIDs.insert(deviceID)
        }
        exclusionStore?.save(excludedDeviceIDs)
        refresh()
    }

    /// Unmutes an input reported as muted outside Shush. Only runs when the user asks for it.
    public func clearOutsideMute(deviceID: String) throws {
        defer { refresh() }
        guard let device = snapshot.mutedOutsideShush.first(where: { $0.id == deviceID }) else { return }
        try devices.clearMute(device)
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
        var mutedOutsideShush: [InputDevice] = []
        for device in connected {
            if intentToMute && !excludedDeviceIDs.contains(device.id) {
                do {
                    try devices.mute(device)
                    mutedByShushIDs.insert(device.id)
                } catch {
                    if device.requiresMuteConfirmation {
                        failures.append("\(device.name): \(error.localizedDescription)")
                    }
                }
            } else if mutedByShushIDs.contains(device.id) {
                do {
                    try devices.restore(device)
                    mutedByShushIDs.remove(device.id)
                } catch {
                    failures.append("\(device.name): \(error.localizedDescription)")
                }
            } else if !intentToMute && device.isInputMuted == true {
                mutedOutsideShush.append(device)
            }
        }

        let canConfirmMute = connected.contains { $0.requiresMuteConfirmation && !excludedDeviceIDs.contains($0.id) }
        let state: MicrophoneSnapshot.State
        if !failures.isEmpty || (intentToMute && !canConfirmMute) {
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
            devices: connected,
            excludedDeviceIDs: excludedDeviceIDs,
            mutedOutsideShush: mutedOutsideShush
        ))
    }

    private func publish(_ next: MicrophoneSnapshot) {
        snapshot = next
        onChange?(next)
    }
}

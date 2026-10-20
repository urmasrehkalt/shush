import CoreAudio
import Foundation
import MicMuteCore

enum AudioControlError: LocalizedError {
    case system(OSStatus)
    case unavailable
    case unsupported
    case disconnected

    var errorDescription: String? {
        switch self {
        case .system(let status): "Core Audio error \(status)"
        case .unavailable: "No input device is available"
        case .unsupported: "This microphone has no writable input mute or volume control"
        case .disconnected: "The microphone is disconnected"
        }
    }
}

@MainActor
final class CoreAudioInputDevices: InputDeviceControlling {
    struct RunningInputs {
        let deviceIDs: Set<AudioDeviceID>
        let isComplete: Bool

        func state(for id: AudioDeviceID) -> Bool? {
            if deviceIDs.contains(id) { return true }
            return isComplete ? false : nil
        }
    }

    private struct SavedControl {
        let address: AudioObjectPropertyAddress
        let previous: InputControlValue
    }

    private var deviceIDs: [String: AudioDeviceID] = [:]
    private var saved: [String: [SavedControl]] = [:]

    func connectedDevices() throws -> [InputDevice] {
        let system = AudioObjectID(kAudioObjectSystemObject)
        let defaultInputID = unsignedProperty(system, selector: kAudioHardwarePropertyDefaultInputDevice)
        let ids = try audioObjectIDs(system, selector: kAudioHardwarePropertyDevices)
        let runningInputs = try? runningInputDeviceIDs()

        var found: [InputDevice] = []
        var currentIDs: [String: AudioDeviceID] = [:]
        for id in ids {
            if unsignedProperty(id, selector: kAudioDevicePropertyDeviceIsAlive) == 0 { continue }
            guard try inputChannelCount(id) > 0 else { continue }
            let uid = try stringProperty(id, selector: kAudioDevicePropertyDeviceUID)
            let name = (try? stringProperty(id, selector: kAudioObjectPropertyName)) ?? uid
            let runningInput = runningInputs?.state(for: id)
            let deviceRunning = unsignedProperty(id, selector: kAudioDevicePropertyDeviceIsRunningSomewhere)
            let requiresConfirmation = defaultInputID == nil || id == defaultInputID
                || runningInput == true
                || (runningInput == nil && (deviceRunning == nil || deviceRunning != 0))
            found.append(InputDevice(
                id: uid,
                name: name,
                isDefault: id == defaultInputID,
                isRunning: runningInput,
                requiresMuteConfirmation: requiresConfirmation,
                isInputMuted: try? isInputMuted(id)
            ))
            currentIDs[uid] = id
        }
        deviceIDs = currentIDs
        return found.sorted {
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }
    }

    private func runningInputDeviceIDs() throws -> RunningInputs {
        let system = AudioObjectID(kAudioObjectSystemObject)
        let processes = try audioObjectIDs(system, selector: kAudioHardwarePropertyProcessObjectList)
        var running = Set<AudioDeviceID>()
        var isComplete = true
        for process in processes {
            guard let active = unsignedProperty(process, selector: kAudioProcessPropertyIsRunningInput) else {
                isComplete = false
                continue
            }
            if active != 0 {
                guard let devices = try? audioObjectIDs(
                    process,
                    selector: kAudioProcessPropertyDevices,
                    scope: kAudioObjectPropertyScopeInput
                ) else {
                    isComplete = false
                    continue
                }
                running.formUnion(devices)
            }
        }
        return RunningInputs(deviceIDs: running, isComplete: isComplete)
    }

    private func audioObjectIDs(
        _ object: AudioObjectID,
        selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) throws -> [AudioObjectID] {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: scope,
            mElement: kAudioObjectPropertyElementMain
        )
        var byteCount: UInt32 = 0
        try check(AudioObjectGetPropertyDataSize(object, &address, 0, nil, &byteCount))
        var ids = [AudioObjectID](repeating: 0, count: Int(byteCount) / MemoryLayout<AudioObjectID>.size)
        if !ids.isEmpty {
            try check(AudioObjectGetPropertyData(object, &address, 0, nil, &byteCount, &ids))
        }
        return ids
    }

    func mute(_ device: InputDevice) throws {
        guard let id = deviceIDs[device.id] else { throw AudioControlError.disconnected }
        if let controls = saved[device.id] {
            for control in controls { try writeVerified(control.previous.muted, address: control.address, on: id) }
            return
        }

        let addresses = try controllableAddresses(on: id)
        var previous: [SavedControl] = []
        do {
            for address in addresses {
                let oldValue = try readValue(address, on: id)
                let control = SavedControl(address: address, previous: oldValue)
                previous.append(control)
                try writeVerified(oldValue.muted, address: address, on: id)
            }
            saved[device.id] = previous
        } catch {
            for control in previous.reversed() {
                try? writeValue(control.previous, address: control.address, on: id)
            }
            throw error
        }
    }

    func restore(_ device: InputDevice) throws {
        guard let id = deviceIDs[device.id] else { throw AudioControlError.disconnected }
        guard let controls = saved[device.id] else { return }
        for control in controls.reversed() {
            try writeValue(control.previous.restored, address: control.address, on: id)
        }
        saved.removeValue(forKey: device.id)
    }

    func clearMute(_ device: InputDevice) throws {
        guard let id = deviceIDs[device.id] else { throw AudioControlError.disconnected }
        for address in try controllableAddresses(on: id) {
            let value = try readValue(address, on: id)
            if value.isMuted { try writeVerified(value.restored, address: address, on: id) }
        }
    }

    /// Reads the same controls `mute` would write, so a device Shush cannot control reports nil.
    private func isInputMuted(_ id: AudioDeviceID) throws -> Bool {
        try controllableAddresses(on: id).contains { try readValue($0, on: id).isMuted }
    }

    func controlDescription(for device: InputDevice) -> String {
        guard let id = deviceIDs[device.id] else { return "disconnected" }
        do {
            let controls = try controllableAddresses(on: id)
            return controls.map { $0.mSelector == kAudioDevicePropertyMute ? "mute" : "volume" }
                .joined(separator: ",")
        } catch {
            return "unsupported (\(error.localizedDescription))"
        }
    }

    private func controllableAddresses(on id: AudioDeviceID) throws -> [AudioObjectPropertyAddress] {
        let channels = try inputChannelCount(id)
        guard channels > 0 else { throw AudioControlError.unavailable }

        let mainMute = address(kAudioDevicePropertyMute, element: kAudioObjectPropertyElementMain)
        if isSettable(mainMute, on: id) { return [mainMute] }

        let mainVolume = address(kAudioDevicePropertyVolumeScalar, element: kAudioObjectPropertyElementMain)
        if isSettable(mainVolume, on: id) { return [mainVolume] }

        var addresses: [AudioObjectPropertyAddress] = []
        for channel in 1...channels {
            let mute = address(kAudioDevicePropertyMute, element: UInt32(channel))
            let volume = address(kAudioDevicePropertyVolumeScalar, element: UInt32(channel))
            if isSettable(mute, on: id) {
                addresses.append(mute)
            } else if isSettable(volume, on: id) {
                addresses.append(volume)
            } else {
                throw AudioControlError.unsupported
            }
        }
        return addresses
    }

    private func address(_ selector: AudioObjectPropertySelector, element: AudioObjectPropertyElement) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeInput,
            mElement: element
        )
    }

    private func isSettable(_ address: AudioObjectPropertyAddress, on id: AudioDeviceID) -> Bool {
        var address = address
        guard AudioObjectHasProperty(id, &address) else { return false }
        var settable = DarwinBoolean(false)
        return AudioObjectIsPropertySettable(id, &address, &settable) == noErr && settable.boolValue
    }

    private func unsignedProperty(_ id: AudioObjectID, selector: AudioObjectPropertySelector) -> UInt32? {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectHasProperty(id, &address) else { return nil }
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value
    }

    private func readValue(_ address: AudioObjectPropertyAddress, on id: AudioDeviceID) throws -> InputControlValue {
        var address = address
        var size: UInt32 = UInt32(MemoryLayout<UInt32>.size)
        if address.mSelector == kAudioDevicePropertyMute {
            var value: UInt32 = 0
            try check(AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value))
            return .mute(value)
        }
        var value: Float32 = 0
        try check(AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value))
        return .volume(value)
    }

    private func writeVerified(_ value: InputControlValue, address: AudioObjectPropertyAddress, on id: AudioDeviceID) throws {
        try writeValue(value, address: address, on: id)
        guard try readValue(address, on: id).isMuted == value.isMuted else { throw AudioControlError.unsupported }
    }

    private func writeValue(_ value: InputControlValue, address: AudioObjectPropertyAddress, on id: AudioDeviceID) throws {
        var address = address
        switch value {
        case .mute(var value):
            try check(AudioObjectSetPropertyData(id, &address, 0, nil, UInt32(MemoryLayout<UInt32>.size), &value))
        case .volume(var value):
            try check(AudioObjectSetPropertyData(id, &address, 0, nil, UInt32(MemoryLayout<Float32>.size), &value))
        }
    }

    private func inputChannelCount(_ id: AudioDeviceID) throws -> Int {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamConfiguration,
            mScope: kAudioObjectPropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        try check(AudioObjectGetPropertyDataSize(id, &address, 0, nil, &size))
        let buffer = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { buffer.deallocate() }
        try check(AudioObjectGetPropertyData(id, &address, 0, nil, &size, buffer))
        let list = buffer.assumingMemoryBound(to: AudioBufferList.self)
        return UnsafeMutableAudioBufferListPointer(list).reduce(0) { $0 + Int($1.mNumberChannels) }
    }

    private func stringProperty(_ id: AudioDeviceID, selector: AudioObjectPropertySelector) throws -> String {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        try check(AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value))
        guard let value else { throw AudioControlError.unavailable }
        return value.takeRetainedValue() as String
    }

    private func check(_ status: OSStatus) throws {
        guard status == noErr else { throw AudioControlError.system(status) }
    }
}

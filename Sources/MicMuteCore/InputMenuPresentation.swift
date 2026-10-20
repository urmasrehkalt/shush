import Foundation

public struct InputMenuPresentation: Equatable, Sendable {
    public struct Entry: Equatable, Sendable {
        public let id: String
        public let name: String
        public let title: String
        public let isInUse: Bool
        /// False when the user excluded this input from muting.
        public let isControlled: Bool
        public let isMutedOutsideShush: Bool
        public var unmuteTitle: String { "Unmute \(name)" }

        public init(
            id: String,
            name: String,
            title: String,
            isInUse: Bool,
            isControlled: Bool = true,
            isMutedOutsideShush: Bool = false
        ) {
            self.id = id
            self.name = name
            self.title = title
            self.isInUse = isInUse
            self.isControlled = isControlled
            self.isMutedOutsideShush = isMutedOutsideShush
        }
    }

    public let entries: [Entry]
    public var rows: [String] { entries.map(\.title) }

    public init(snapshot: MicrophoneSnapshot) {
        self.init(
            devices: snapshot.devices,
            excludedDeviceIDs: snapshot.excludedDeviceIDs,
            mutedOutsideShushIDs: Set(snapshot.mutedOutsideShush.map(\.id))
        )
    }

    public init(devices: [InputDevice], excludedDeviceIDs: Set<String> = [], mutedOutsideShushIDs: Set<String> = []) {
        entries = devices.sorted {
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }.map { device in
            let isControlled = !excludedDeviceIDs.contains(device.id)
            let isMutedOutsideShush = mutedOutsideShushIDs.contains(device.id)
            var details: [String] = []
            if device.isDefault { details.append("Default") }
            switch device.isRunning {
            case .some(true): details.append("In use")
            case nil: details.append("Activity unknown")
            case .some(false): break
            }
            if !isControlled { details.append("Excluded") }
            if isMutedOutsideShush { details.append("Muted outside Shush") }
            let title = details.isEmpty ? device.name : "\(device.name) (\(details.joined(separator: ", ")))"
            return Entry(
                id: device.id,
                name: device.name,
                title: title,
                isInUse: device.isRunning == true,
                isControlled: isControlled,
                isMutedOutsideShush: isMutedOutsideShush
            )
        }
    }
}

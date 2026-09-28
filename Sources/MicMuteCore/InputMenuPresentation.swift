import Foundation

public struct InputMenuPresentation: Equatable, Sendable {
    public struct Entry: Equatable, Sendable {
        public let id: String
        public let title: String
        public let isInUse: Bool

        public init(id: String, title: String, isInUse: Bool) {
            self.id = id
            self.title = title
            self.isInUse = isInUse
        }
    }

    public let entries: [Entry]
    public var rows: [String] { entries.map(\.title) }

    public init(devices: [InputDevice]) {
        entries = devices.sorted {
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }.map { device in
            var details: [String] = []
            if device.isDefault { details.append("Default") }
            switch device.isRunning {
            case .some(true): details.append("In use")
            case nil: details.append("Activity unknown")
            case .some(false): break
            }
            let title = details.isEmpty ? device.name : "\(device.name) (\(details.joined(separator: ", ")))"
            return Entry(id: device.id, title: title, isInUse: device.isRunning == true)
        }
    }
}

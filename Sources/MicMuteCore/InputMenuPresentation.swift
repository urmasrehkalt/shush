import Foundation

public struct InputMenuPresentation: Equatable, Sendable {
    public let rows: [String]

    public init(devices: [InputDevice]) {
        rows = devices.sorted {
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
            return details.isEmpty ? device.name : "\(device.name) (\(details.joined(separator: ", ")))"
        }
    }
}

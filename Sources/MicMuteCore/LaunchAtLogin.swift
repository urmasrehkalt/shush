/// What macOS reports about Shush as a login item.
public enum LoginItemStatus: Equatable, Sendable {
    case notRegistered
    case enabled
    case requiresApproval
}

/// The system's login item service, faked in tests.
@MainActor
public protocol LoginItemControlling {
    var status: LoginItemStatus { get }
    func register() throws
    func unregister() throws
}

/// The "Open at Login" menu item's title and checkmark for one login item status.
public struct LaunchAtLoginPresentation: Equatable, Sendable {
    public let title: String
    public let isChecked: Bool

    public init(status: LoginItemStatus) {
        title = status == .requiresApproval ? "Open at Login (approve in Login Items)" : "Open at Login"
        isChecked = status == .enabled
    }
}

/// What choosing "Open at Login" does.
@MainActor
public final class LaunchAtLogin {
    public struct ToggleError: Error {
        public let title: String
        public let underlying: Error
    }

    private let service: LoginItemControlling

    public init(service: LoginItemControlling) {
        self.service = service
    }

    /// Reads the system status once.
    public func presentation() -> LaunchAtLoginPresentation {
        LaunchAtLoginPresentation(status: service.status)
    }

    /// Turns opening at login on or off. Returns true when the user has to approve it in Login Items settings.
    public func toggle() throws(ToggleError) -> Bool {
        switch service.status {
        case .requiresApproval:
            return true
        case .enabled:
            do { try service.unregister() } catch {
                throw ToggleError(title: "Could not stop Shush opening at login", underlying: error)
            }
            return false
        case .notRegistered:
            do { try service.register() } catch {
                throw ToggleError(title: "Could not make Shush open at login", underlying: error)
            }
            return service.status == .requiresApproval
        }
    }
}

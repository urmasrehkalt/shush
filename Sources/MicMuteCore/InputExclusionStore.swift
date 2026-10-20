import Foundation

/// Saves the UIDs of inputs the user chose not to let Shush mute. Unknown inputs are controlled.
public final class InputExclusionStore {
    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, key: String = "excludedInputUIDs") {
        self.defaults = defaults
        self.key = key
    }

    public func load() -> Set<String> {
        Set(defaults.stringArray(forKey: key) ?? [])
    }

    public func save(_ deviceIDs: Set<String>) {
        defaults.set(deviceIDs.sorted(), forKey: key)
    }
}

import Foundation

/// A throwaway UserDefaults suite; callers remove it with `removePersistentDomain(forName:)`.
func isolatedDefaults() -> (UserDefaults, String) {
    let suite = "ee.urmasrehkalt.ShushTests.\(UUID().uuidString)"
    return (UserDefaults(suiteName: suite)!, suite)
}

import Foundation

public final class BadgePlacementStore {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load(displayID: String) -> BadgePlacement? {
        guard let values = defaults.array(forKey: key(for: displayID)),
              values.count == 2,
              let horizontal = values[0] as? NSNumber,
              let vertical = values[1] as? NSNumber else { return nil }
        return BadgePlacement(horizontal: horizontal.doubleValue, vertical: vertical.doubleValue)
    }

    public func save(_ placement: BadgePlacement, displayID: String) {
        defaults.set([placement.horizontal, placement.vertical], forKey: key(for: displayID))
    }

    private func key(for displayID: String) -> String {
        "ee.urmasrehkalt.Shush.badgePosition.\(displayID)"
    }
}

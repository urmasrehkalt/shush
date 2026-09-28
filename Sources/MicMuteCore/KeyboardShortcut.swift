import Foundation

public struct KeyboardShortcut: Codable, Equatable, Sendable {
    public struct Modifiers: OptionSet, Codable, Sendable {
        public let rawValue: UInt8

        public init(rawValue: UInt8) { self.rawValue = rawValue }

        public static let command = Self(rawValue: 1 << 0)
        public static let control = Self(rawValue: 1 << 1)
        public static let option = Self(rawValue: 1 << 2)
        public static let shift = Self(rawValue: 1 << 3)
        public static let all: Self = [.command, .control, .option, .shift]
    }

    public let keyCode: UInt32
    public let modifiers: Modifiers
    public let keyLabel: String

    public init(keyCode: UInt32, modifiers: Modifiers, keyLabel: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.keyLabel = keyLabel
    }

    public static let f5 = Self(keyCode: 96, modifiers: [], keyLabel: "F5")
    public static let optionZ = Self(keyCode: 6, modifiers: [.option], keyLabel: "Z")
    public static let presets: [Self] = [
        .f5,
        .optionZ,
        .init(keyCode: 46, modifiers: [.control, .option], keyLabel: "M"),
        .init(keyCode: 46, modifiers: [.command, .shift], keyLabel: "M"),
        .init(keyCode: 46, modifiers: [.control, .shift], keyLabel: "M"),
    ]

    public var isValid: Bool {
        guard keyCode < 128, !keyLabel.isEmpty, keyLabel.count <= 12,
              !keyLabel.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains),
              modifiers.subtracting(.all).isEmpty else { return false }
        return modifiers.contains(.command) || modifiers.contains(.control) || modifiers.contains(.option)
            || self == .f5
    }

    public var displayName: String {
        var parts = ""
        if modifiers.contains(.control) { parts += "⌃" }
        if modifiers.contains(.option) { parts += "⌥" }
        if modifiers.contains(.shift) { parts += "⇧" }
        if modifiers.contains(.command) { parts += "⌘" }
        return parts + keyLabel
    }

    public func hasSameKeys(as other: Self) -> Bool {
        keyCode == other.keyCode && modifiers == other.modifiers
    }
}

public final class KeyboardShortcutStore {
    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, key: String = "muteShortcut") {
        self.defaults = defaults
        self.key = key
    }

    public func load() -> KeyboardShortcut {
        guard let data = defaults.data(forKey: key),
              let shortcut = try? JSONDecoder().decode(KeyboardShortcut.self, from: data),
              shortcut.isValid else { return .f5 }
        return shortcut
    }

    public func save(_ shortcut: KeyboardShortcut) {
        guard shortcut.isValid, let data = try? JSONEncoder().encode(shortcut) else { return }
        defaults.set(data, forKey: key)
    }
}

@MainActor
public final class KeyboardShortcutSelection {
    private let store: KeyboardShortcutStore
    private let register: @MainActor (KeyboardShortcut) -> Bool
    public private(set) var selected: KeyboardShortcut
    public private(set) var isActive = false

    public init(store: KeyboardShortcutStore, register: @escaping @MainActor (KeyboardShortcut) -> Bool) {
        self.store = store
        self.register = register
        selected = store.load()
    }

    public func retry() {
        if !isActive { isActive = register(selected) }
    }

    @discardableResult
    public func choose(_ shortcut: KeyboardShortcut) -> Bool {
        guard shortcut.isValid else { return false }
        if isActive && selected.hasSameKeys(as: shortcut) { return true }
        guard register(shortcut) else { return false }
        selected = shortcut
        isActive = true
        store.save(shortcut)
        return true
    }
}

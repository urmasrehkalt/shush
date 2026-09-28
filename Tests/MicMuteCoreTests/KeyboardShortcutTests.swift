import Carbon
import Foundation
import Testing
@testable import MicMuteCore

@MainActor
struct KeyboardShortcutTests {
    @Test func validatesShortcutAndFormatsModifiers() {
        #expect(KeyboardShortcut.f5.isValid)
        let presetsAreValid = KeyboardShortcut.presets.allSatisfy { $0.isValid }
        #expect(presetsAreValid)
        #expect(KeyboardShortcut.presets.map(\.displayName) == ["F5", "⌥Z", "⌃⌥M", "⇧⌘M", "⌃⇧M"])
        #expect(KeyboardShortcut.optionZ.keyCode == UInt32(kVK_ANSI_Z))
        #expect(KeyboardShortcut.optionZ.modifiers == [.option])
        #expect(!KeyboardShortcut(keyCode: 46, modifiers: [.shift], keyLabel: "M").isValid)
        #expect(!KeyboardShortcut(keyCode: 200, modifiers: [.command], keyLabel: "M").isValid)
        #expect(!KeyboardShortcut(keyCode: 46, modifiers: [.command], keyLabel: "M\n").isValid)
    }

    @Test func storedSelectionSurvivesRestartAndInvalidDataFallsBackToF5() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = KeyboardShortcutStore(defaults: defaults)
        let custom = KeyboardShortcut(keyCode: 0, modifiers: [.control, .option], keyLabel: "A")

        #expect(store.load() == .f5)
        store.save(custom)
        #expect(KeyboardShortcutStore(defaults: defaults).load() == custom)
        defaults.set(Data("broken".utf8), forKey: "muteShortcut")
        #expect(store.load() == .f5)
    }

    @Test func failedSwitchRetainsWorkingSelectionAndSavedChoice() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = KeyboardShortcutStore(defaults: defaults)
        let working = KeyboardShortcut.presets[2]
        let conflicting = KeyboardShortcut.presets[3]
        var registered: [KeyboardShortcut] = []
        let selection = KeyboardShortcutSelection(store: store) { shortcut in
            registered.append(shortcut)
            return !shortcut.hasSameKeys(as: conflicting)
        }

        selection.retry()
        #expect(selection.isActive)
        #expect(selection.choose(working))
        #expect(!selection.choose(conflicting))
        #expect(selection.selected == working)
        #expect(store.load() == working)
        #expect(registered == [.f5, working, conflicting])
    }

    @Test func unavailableSavedShortcutCanBeReplacedAndInvalidOneCannot() {
        let (defaults, suite) = isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = KeyboardShortcutStore(defaults: defaults)
        let unavailable = KeyboardShortcut.presets[2]
        store.save(unavailable)
        let selection = KeyboardShortcutSelection(store: store) { shortcut in
            !shortcut.hasSameKeys(as: unavailable)
        }

        selection.retry()
        #expect(!selection.isActive)
        #expect(!selection.choose(.init(keyCode: 46, modifiers: [], keyLabel: "M")))
        #expect(selection.selected == unavailable)
        #expect(selection.choose(.f5))
        #expect(selection.isActive)
        #expect(store.load() == .f5)
    }

    private func isolatedDefaults() -> (UserDefaults, String) {
        let suite = "ee.urmasrehkalt.ShushTests.\(UUID().uuidString)"
        return (UserDefaults(suiteName: suite)!, suite)
    }
}

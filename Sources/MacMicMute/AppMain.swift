import AppKit
import Carbon
import MicMuteCore
import ServiceManagement

@MainActor
private struct MainAppLoginItem: LoginItemControlling {
    var status: LoginItemStatus {
        switch SMAppService.mainApp.status {
        case .enabled: .enabled
        case .requiresApproval: .requiresApproval
        default: .notRegistered
        }
    }

    func register() throws { try SMAppService.mainApp.register() }
    func unregister() throws { try SMAppService.mainApp.unregister() }
}

@MainActor
private final class MenuBarApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let audio = CoreAudioInputDevices()
    private lazy var controller = MicrophoneController(devices: audio, exclusionStore: InputExclusionStore())
    private let onScreenBadge = OnScreenBadge()
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private let toggleItem = NSMenuItem(title: "Mute microphone", action: #selector(toggleMute), keyEquivalent: "")
    private let deviceHeaderItem = NSMenuItem(title: "Available inputs", action: nil, keyEquivalent: "")
    private var deviceItems: [NSMenuItem] = []
    private var displayedDeviceEntries: [InputMenuPresentation.Entry] = []
    private let problemItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private var unmuteItems: [NSMenuItem] = []
    private let controlledInputsItem = NSMenuItem(title: "Inputs Shush mutes", action: nil, keyEquivalent: "")
    private let hotkeyItem = NSMenuItem(title: "Shortcut: checking", action: nil, keyEquivalent: "")
    private var displayedShortcut: KeyboardShortcut?
    private var displayedShortcutActive: Bool?
    private lazy var shortcutSelection = KeyboardShortcutSelection(store: KeyboardShortcutStore()) { [weak self] shortcut in
        self?.registerHotkey(shortcut) ?? false
    }
    private var hotkey = F5Hotkey()
    private var hotkeyRef: EventHotKeyRef?
    private var hotkeyHandler: EventHandlerRef?
    private var nextHotkeyIdentifier = F5Hotkey.identifier
    private var isRecordingShortcut = false
    private var pollTimer: Timer?
    private let launchAtLogin = LaunchAtLogin(service: MainAppLoginItem())
    private let launchAtLoginItem = NSMenuItem(title: "Open at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        statusItem.button?.imagePosition = .imageLeading
        menu.autoenablesItems = false
        menu.delegate = self
        statusItem.menu = menu

        toggleItem.target = self
        menu.addItem(toggleItem)
        menu.addItem(.separator())
        deviceHeaderItem.isEnabled = false
        menu.addItem(deviceHeaderItem)
        menu.addItem(problemItem)
        menu.addItem(controlledInputsItem)
        menu.addItem(.separator())
        menu.addItem(hotkeyItem)

        let settingsItem = NSMenuItem(title: "Open Keyboard settings", action: #selector(openKeyboardSettings), keyEquivalent: "")
        settingsItem.target = self
        menu.addItem(settingsItem)
        menu.addItem(.separator())

        launchAtLoginItem.target = self
        menu.addItem(launchAtLoginItem)

        let quitItem = NSMenuItem(title: "Quit Shush!", action: #selector(quit), keyEquivalent: "")
        quitItem.target = self
        menu.addItem(quitItem)

        controller.onChange = { [weak self] snapshot in self?.update(snapshot) }
        controller.refresh()
        shortcutSelection.retry()
        updateShortcutMenu()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.controller.refresh()
                if self?.isRecordingShortcut == false { self?.shortcutSelection.retry() }
                self?.updateShortcutMenu()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if controller.snapshot.intentToMute { controller.toggle() }
        if controller.hasPendingRestoration {
            let alert = NSAlert()
            alert.messageText = "Some microphone settings could not be restored"
            alert.informativeText = "Reconnect the microphone and try again. Quitting now may leave its input muted."
            alert.addButton(withTitle: "Keep Running")
            alert.addButton(withTitle: "Quit Anyway")
            if alert.runModal() == .alertFirstButtonReturn { return .terminateCancel }
        }
        pollTimer?.invalidate()
        if let hotkeyRef { UnregisterEventHotKey(hotkeyRef) }
        if let hotkeyHandler { RemoveEventHandler(hotkeyHandler) }
        return .terminateNow
    }

    @objc private func toggleMute() {
        controller.toggle()
    }

    @objc private func toggleControlled(_ sender: NSMenuItem) {
        guard let entry = sender.representedObject as? InputMenuPresentation.Entry else { return }
        controller.setControlled(!entry.isControlled, deviceID: entry.id)
    }

    @objc private func clearOutsideMute(_ sender: NSMenuItem) {
        guard let entry = sender.representedObject as? InputMenuPresentation.Entry else { return }
        do {
            try controller.clearOutsideMute(deviceID: entry.id)
        } catch {
            let alert = NSAlert()
            alert.messageText = "Could not unmute \(entry.name)"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }

    @objc private func openKeyboardSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if try launchAtLogin.toggle() { SMAppService.openSystemSettingsLoginItems() }
        } catch {
            let alert = NSAlert()
            alert.messageText = error.title
            alert.informativeText = error.underlying.localizedDescription
            alert.runModal()
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        let presentation = launchAtLogin.presentation()
        launchAtLoginItem.title = presentation.title
        launchAtLoginItem.state = presentation.isChecked ? .on : .off
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func update(_ snapshot: MicrophoneSnapshot) {
        let presentation = MenuBarPresentation(snapshot: snapshot)
        onScreenBadge.update(OnScreenBadgePresentation(snapshot: snapshot))
        statusItem.button?.image = MicrophoneIcon.image(muted: presentation.usesProhibitionMark)
        statusItem.button?.title = presentation.isWarning ? "!" : ""
        statusItem.button?.toolTip = presentation.tooltip
        toggleItem.title = presentation.actionTitle
        let entries = InputMenuPresentation(snapshot: snapshot).entries
        let visibleEntries = entries.isEmpty
            ? [InputMenuPresentation.Entry(id: "", name: "", title: "No microphone inputs available", isInUse: false)]
            : entries
        if visibleEntries != displayedDeviceEntries {
            for item in deviceItems + unmuteItems { menu.removeItem(item) }
            deviceItems = visibleEntries.enumerated().map { index, entry in
                let item = NSMenuItem(title: entry.title, action: nil, keyEquivalent: "")
                item.isEnabled = entry.isInUse
                item.state = entry.isInUse ? .on : .off
                item.indentationLevel = 1
                menu.insertItem(item, at: menu.index(of: deviceHeaderItem) + 1 + index)
                return item
            }
            unmuteItems = entries.filter(\.isMutedOutsideShush).enumerated().map { index, entry in
                let item = NSMenuItem(title: entry.unmuteTitle, action: #selector(clearOutsideMute(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = entry
                item.image = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: "Warning")
                menu.insertItem(item, at: menu.index(of: problemItem) + 1 + index)
                return item
            }
            let choices = NSMenu()
            for entry in entries {
                let item = NSMenuItem(title: entry.name, action: #selector(toggleControlled(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = entry
                item.state = entry.isControlled ? .on : .off
                choices.addItem(item)
            }
            controlledInputsItem.submenu = choices
            controlledInputsItem.isHidden = entries.isEmpty
            displayedDeviceEntries = visibleEntries
        }
        problemItem.isHidden = snapshot.failures.isEmpty
        if !snapshot.failures.isEmpty {
            problemItem.title = "Unable to mute \(snapshot.failures.count) microphone(s)"
            let details = NSMenu()
            for failure in snapshot.failures {
                details.addItem(NSMenuItem(title: failure, action: nil, keyEquivalent: ""))
            }
            problemItem.submenu = details
        } else {
            problemItem.submenu = nil
        }
    }

    private func registerHotkey(_ shortcut: KeyboardShortcut) -> Bool {
        if hotkeyHandler == nil {
            let callback: EventHandlerUPP = { _, event, context in
                guard let event, let context else { return OSStatus(eventNotHandledErr) }
                var identifier = EventHotKeyID()
                let result = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &identifier
                )
                guard result == noErr else { return result }
                let kind = GetEventKind(event)
                let app = Unmanaged<MenuBarApp>.fromOpaque(context).takeUnretainedValue()
                DispatchQueue.main.async {
                    guard !app.isRecordingShortcut else { return }
                    let action: F5Hotkey.Event = kind == UInt32(kEventHotKeyPressed) ? .pressed : .released
                    if app.hotkey.shouldToggle(
                        event: action,
                        signature: identifier.signature,
                        identifier: identifier.id
                    ) {
                        app.toggleMute()
                    }
                }
                return noErr
            }
            var events = [
                EventTypeSpec(eventClass: UInt32(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
                EventTypeSpec(eventClass: UInt32(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased)),
            ]
            let context = Unmanaged.passUnretained(self).toOpaque()
            let result = InstallEventHandler(GetApplicationEventTarget(), callback, events.count, &events, context, &hotkeyHandler)
            guard result == noErr else { return false }
        }
        nextHotkeyIdentifier &+= 1
        let identifier = EventHotKeyID(signature: F5Hotkey.signature, id: nextHotkeyIdentifier)
        var candidate: EventHotKeyRef?
        let result = RegisterEventHotKey(shortcut.keyCode, carbonModifiers(for: shortcut.modifiers),
                                        identifier, GetApplicationEventTarget(), 0, &candidate)
        guard result == noErr, let candidate else { return false }
        if let hotkeyRef { UnregisterEventHotKey(hotkeyRef) }
        hotkeyRef = candidate
        hotkey = F5Hotkey(identifier: identifier.id)
        return true
    }

    private func carbonModifiers(for modifiers: KeyboardShortcut.Modifiers) -> UInt32 {
        var result: UInt32 = 0
        if modifiers.contains(.command) { result |= UInt32(cmdKey) }
        if modifiers.contains(.control) { result |= UInt32(controlKey) }
        if modifiers.contains(.option) { result |= UInt32(optionKey) }
        if modifiers.contains(.shift) { result |= UInt32(shiftKey) }
        return result
    }

    private func updateShortcutMenu() {
        let selected = shortcutSelection.selected
        guard selected != displayedShortcut || shortcutSelection.isActive != displayedShortcutActive else { return }
        displayedShortcut = selected
        displayedShortcutActive = shortcutSelection.isActive
        hotkeyItem.title = "Shortcut: \(selected.displayName) (\(shortcutSelection.isActive ? "active" : "unavailable"))"
        let options = NSMenu()
        for (index, preset) in KeyboardShortcut.presets.enumerated() {
            let item = NSMenuItem(title: preset.displayName, action: #selector(selectPreset(_:)), keyEquivalent: "")
            item.target = self
            item.tag = index
            item.state = selected.hasSameKeys(as: preset) ? .on : .off
            options.addItem(item)
        }
        if !KeyboardShortcut.presets.contains(where: { selected.hasSameKeys(as: $0) }) {
            let custom = NSMenuItem(title: "Custom: \(selected.displayName)", action: nil, keyEquivalent: "")
            custom.state = .on
            options.addItem(custom)
        }
        options.addItem(.separator())
        let record = NSMenuItem(title: "Record Custom Shortcut…", action: #selector(recordShortcut), keyEquivalent: "")
        record.target = self
        options.addItem(record)
        hotkeyItem.submenu = options
    }

    @objc private func selectPreset(_ sender: NSMenuItem) {
        guard KeyboardShortcut.presets.indices.contains(sender.tag) else { return }
        selectShortcut(KeyboardShortcut.presets[sender.tag])
    }

    @objc private func recordShortcut() {
        let alert = NSAlert()
        alert.messageText = "Record a mute shortcut"
        alert.informativeText = "Press a key with Command, Control, or Option. Press Escape to cancel."
        let useButton = alert.addButton(withTitle: "Use Shortcut")
        useButton.isEnabled = false
        let cancelButton = alert.addButton(withTitle: "Cancel")
        let recorder = ShortcutRecorder(frame: NSRect(x: 0, y: 0, width: 300, height: 42))
        var captured: KeyboardShortcut?
        recorder.onCapture = { shortcut in
            captured = shortcut
            useButton.isEnabled = true
        }
        recorder.onCancel = { cancelButton.performClick(nil) }
        alert.accessoryView = recorder
        alert.window.initialFirstResponder = recorder
        isRecordingShortcut = true
        NSApp.activate(ignoringOtherApps: true)
        let result = alert.runModal()
        isRecordingShortcut = false
        if result == .alertFirstButtonReturn, let captured { selectShortcut(captured) }
    }

    private func selectShortcut(_ shortcut: KeyboardShortcut) {
        let previousWasActive = shortcutSelection.isActive
        if !shortcutSelection.choose(shortcut) {
            let alert = NSAlert()
            alert.messageText = "Shortcut unavailable"
            let previousStatus = previousWasActive
                ? "Your previous shortcut is still active."
                : "No shortcut is currently active. You can still use the menu bar."
            alert.informativeText = "macOS or another app may already be using \(shortcut.displayName). \(previousStatus)"
            alert.runModal()
        }
        updateShortcutMenu()
    }
}

@main
struct MacMicMuteApp {
    @MainActor
    static func main() {
        if CommandLine.arguments.contains("--list-inputs") {
            do {
                let audio = CoreAudioInputDevices()
                for device in try audio.connectedDevices() {
                    let muteState = device.isInputMuted.map { $0 ? "muted" : "unmuted" } ?? "unknown"
                    print("\(device.name)\t\(device.id)\t\(audio.controlDescription(for: device))\t\(muteState)")
                }
            } catch {
                fputs("Could not list microphones: \(error.localizedDescription)\n", stderr)
                exit(1)
            }
            return
        }
        let app = NSApplication.shared
        let delegate = MenuBarApp()
        app.delegate = delegate
        app.run()
    }
}

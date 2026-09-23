import AppKit
import Carbon
import MicMuteCore

@MainActor
private final class MenuBarApp: NSObject, NSApplicationDelegate {
    private let audio = CoreAudioInputDevices()
    private lazy var controller = MicrophoneController(devices: audio)
    private let onScreenBadge = OnScreenBadge()
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private let toggleItem = NSMenuItem(title: "Mute microphone", action: #selector(toggleMute), keyEquivalent: "")
    private let deviceItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let problemItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let hotkeyItem = NSMenuItem(title: "F5 shortcut: checking", action: nil, keyEquivalent: "")
    private var hotkey = F5Hotkey()
    private var hotkeyRef: EventHotKeyRef?
    private var hotkeyHandler: EventHandlerRef?
    private var pollTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        statusItem.button?.imagePosition = .imageLeading
        statusItem.menu = menu

        toggleItem.target = self
        menu.addItem(toggleItem)
        menu.addItem(.separator())
        menu.addItem(deviceItem)
        menu.addItem(problemItem)
        menu.addItem(.separator())
        menu.addItem(hotkeyItem)

        let settingsItem = NSMenuItem(title: "Open Keyboard settings", action: #selector(openKeyboardSettings), keyEquivalent: "")
        settingsItem.target = self
        menu.addItem(settingsItem)
        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Shush!", action: #selector(quit), keyEquivalent: "")
        quitItem.target = self
        menu.addItem(quitItem)

        controller.onChange = { [weak self] snapshot in self?.update(snapshot) }
        controller.refresh()
        registerHotkey()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.controller.refresh()
                if self?.hotkeyRef == nil { self?.registerHotkey() }
            }
        }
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

    @objc private func openKeyboardSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") else { return }
        NSWorkspace.shared.open(url)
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
        deviceItem.title = snapshot.deviceNames.isEmpty
            ? "No microphone inputs available"
            : "Available inputs: \(snapshot.deviceNames.joined(separator: ", "))"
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

    private func registerHotkey() {
        guard hotkeyRef == nil else { return }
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
            guard result == noErr else {
                hotkeyItem.title = "F5 shortcut: unavailable"
                return
            }
        }
        let identifier = EventHotKeyID(signature: F5Hotkey.signature, id: F5Hotkey.identifier)
        let result = RegisterEventHotKey(UInt32(kVK_F5), 0, identifier, GetApplicationEventTarget(), 0, &hotkeyRef)
        hotkeyItem.title = result == noErr ? "F5 shortcut: active" : "F5 shortcut: unavailable"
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
                    print("\(device.name)\t\(device.id)\t\(audio.controlDescription(for: device))")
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

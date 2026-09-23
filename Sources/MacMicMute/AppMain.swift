import AppKit
import ApplicationServices
import CoreGraphics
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
    private var eventTap: CFMachPort?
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
        let accessItem = NSMenuItem(title: "Open Accessibility settings", action: #selector(openAccessibilitySettings), keyEquivalent: "")
        accessItem.target = self
        menu.addItem(accessItem)
        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Shush!", action: #selector(quit), keyEquivalent: "")
        quitItem.target = self
        menu.addItem(quitItem)

        controller.onChange = { [weak self] snapshot in self?.update(snapshot) }
        controller.refresh()
        installHotkey()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.controller.refresh()
                if self?.eventTap == nil { self?.installHotkey() }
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
        return .terminateNow
    }

    @objc private func toggleMute() {
        controller.toggle()
    }

    @objc private func openKeyboardSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func openAccessibilitySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func update(_ snapshot: MicrophoneSnapshot) {
        let presentation = MenuBarPresentation(snapshot: snapshot)
        onScreenBadge.update(OnScreenBadgePresentation(snapshot: snapshot))
        statusItem.button?.image = presentation.symbolName == "mic.fill"
            ? MicrophoneIcon.image(muted: presentation.usesProhibitionMark)
            : NSImage(systemSymbolName: presentation.symbolName, accessibilityDescription: presentation.tooltip)
        statusItem.button?.toolTip = presentation.tooltip
        toggleItem.title = presentation.actionTitle
        deviceItem.title = snapshot.deviceNames.isEmpty
            ? "No microphones connected"
            : "Devices: \(snapshot.deviceNames.joined(separator: ", "))"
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

    private func installHotkey() {
        guard eventTap == nil else { return }
        guard AXIsProcessTrusted() else {
            hotkeyItem.title = "F5 shortcut: grant Accessibility access"
            return
        }
        let callback: CGEventTapCallBack = { _, type, event, context in
            guard let context else { return Unmanaged.passUnretained(event) }
            let app = Unmanaged<MenuBarApp>.fromOpaque(context).takeUnretainedValue()
            let otherModifiers = event.flags.intersection([.maskCommand, .maskControl, .maskAlternate, .maskShift])
            if type == .keyDown,
               F5Hotkey.shouldToggle(
                   keyCode: event.getIntegerValueField(.keyboardEventKeycode),
                   isRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0,
                   hasOtherModifiers: !otherModifiers.isEmpty
               ) {
                DispatchQueue.main.async { app.toggleMute() }
                return nil
            }
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                DispatchQueue.main.async { app.reenableHotkey() }
            }
            return Unmanaged.passUnretained(event)
        }
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
        let context = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: callback,
            userInfo: context
        ) else {
            hotkeyItem.title = "F5 shortcut: grant Accessibility access"
            return
        }
        eventTap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        hotkeyItem.title = "F5 shortcut: active"
    }

    private func reenableHotkey() {
        guard let eventTap else { return }
        CGEvent.tapEnable(tap: eventTap, enable: true)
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

# Shush!

<img src="Resources/Shush-preview.png" alt="Shush! app icon" width="112">

Shush! is a small menu bar app for macOS 15 and later. Press **F5** or a shortcut you choose to toggle microphone mute from any app. A menu bar icon shows the current state, and a translucent badge stays on screen while mute is requested.

Shush! attempts to mute the input devices available to macOS, including a newly added microphone or one selected by another app. It warns if it cannot control the system's default microphone or an input currently in use.

## Build and install

You need a Mac running macOS 15 or later and Apple's Swift 6 command-line tools. From a checkout of this repository, run:

```sh
./scripts/build-app.sh
```

The app is created at `dist/Shush!.app`. Open it from there to try it, or drag it to **Applications** for regular use. The build script signs the app locally with an ad hoc signature; it does not produce a notarized distribution build.

```sh
open "dist/Shush!.app"
```

Shush! appears in the menu bar rather than the Dock. To launch it at sign-in, add it in **System Settings → General → Login Items & Extensions → Open at Login**.

## Choose a shortcut

Shush! uses **F5** by default. Open the menu bar icon's **Shortcut** submenu to choose **F5**, **Option + Z** (an easy two-key left-hand choice), **Control + Option + M**, **Command + Shift + M**, or **Control + Shift + M**. Choose **Record Custom Shortcut…** to press your own key with Command, Control, or Option. The menu shows the selected shortcut and whether macOS registered it successfully. Your choice is saved for the next launch. To return to F5, select **F5** from the submenu.

Shush! registers the shortcut globally and does not need Accessibility or Input Monitoring permission. If macOS or another app has already registered a combination, Shush! keeps the previously working shortcut and shows an error. Choose a different combination in that case.

On Apple keyboards, F5 may be assigned to Dictation. With the usual function-row behavior, press **Fn + F5** to send F5 to Shush!. For a single-key F5 shortcut, enable **Use F1, F2, etc. keys as standard function keys** in **System Settings → Keyboard → Keyboard Shortcuts → Function Keys**. This changes the entire function row: hold **Fn** to use the printed hardware controls. You may also need to change the Dictation shortcut in Keyboard settings.

## Use Shush!

Press your selected shortcut or choose **Mute microphone** from the menu bar. Repeat to restore the previous input settings. Shush! checks input devices about once per second while running and applies the active mute request when devices change.

The menu lists each available microphone on its own row. **Default** marks the input selected in macOS Sound settings. A checkmark and **In use** mark an input Core Audio reports as currently running; its text is darker than idle inputs. An app may use a different input from the default, and a microphone can carry both labels. **Activity unknown** means macOS did not report its running state. Shush! does not identify which app is using an input.

By default Shush! mutes every input it can control. To leave an input alone, for example a recording microphone you never use for calls, uncheck it in **Inputs Shush mutes**. Its row then shows **Excluded**, and Shush! never mutes it; if Shush! had already muted it, unchecking restores it. Your choice is saved by device and survives a restart. Newly connected inputs are checked.

macOS remembers each input's mute setting, even across restarts and reconnects, so an input can stay muted without Shush! knowing (for example after quitting Shush! while an input was disconnected, or after another app muted it). While Shush! mute is off, an input whose mute is on or whose volume is zero is marked **Muted outside Shush**, the menu bar icon shows `!`, and an on-screen badge reads **MIC MUTED OUTSIDE SHUSH**. Choose **Unmute <input name>** in the menu to clear it. Shush! never clears it on its own.

| Indicator | Meaning |
| --- | --- |
| Microphone | Shush! mute is off. |
| Microphone with a circle and slash | Mute was requested and the current/default input devices were controlled successfully. |
| Microphone with an `!` beside it | A current/default input could not be muted, a setting could not be restored, no current input was detected, or an input is muted outside Shush!. Open the menu for details; a slashed microphone still means mute was requested, not that it succeeded. |

While mute is requested, each display shows a small translucent badge with the slashed microphone icon: **MIC MUTED** when current/default inputs are controlled, or **MUTE UNAVAILABLE** when mute cannot be confirmed. Drag a badge to move it; Shush! saves its position for that display. The badge disappears when mute is turned off.

## Device support and limits

Shush! uses a device's input mute control when available. Otherwise, it sets a supported input volume control to zero and restores the previous value when unmuted. It tries to mute all available inputs in advance because a call app can use a microphone other than the macOS default.

macOS can list an idle iPhone Continuity microphone or virtual audio driver even when no accessory is plugged in. If such an idle, non-default input exposes no writable mute or volume control, it does not trigger a warning. Shush! reports a warning if that input becomes the default or starts running. It checks again about once per second, so audio might pass before the warning appears. Another app or a hardware control can also change an input setting between checks. **Do not rely on Shush! as a security boundary or a guarantee that no audio can be transmitted.**

To inspect local input devices, their available controls, and whether each is muted, without changing them:

```sh
"dist/Shush!.app/Contents/MacOS/MacMicMute" --list-inputs
```

## Uninstall

Choose **Quit Shush!** from the menu bar first so the app can restore the previous microphone settings. If restoration fails, it will warn you before quitting. Remove Shush! from **Open at Login** if you added it, and move `Shush!.app` from Applications to the Trash. If you granted Accessibility access to an older version, you can remove that entry in **System Settings → Privacy & Security → Accessibility**; the current version does not use it.

To remove saved badge positions, excluded inputs, and other app preferences as well, run:

```sh
defaults delete ee.urmasrehkalt.MacMicMute
```

## Development

Run the automated tests with `swift test`. They use simulated input devices and need no microphone or account. The app icon can be regenerated with `./scripts/generate-icon.sh`; its source is `scripts/render-app-icon.swift`.

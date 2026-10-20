# Shush!: Project Context

Follows the global rules in `~/.claude/CLAUDE.md` and `~/.claude/rules/`. This file
adds what is specific to this project. It overrides a global rule only under Overrides.

## Environment

- macOS 15+ menu bar app, Swift 6 package (`Package.swift`); no server, no ports, no credentials
- Build the app: `./scripts/build-app.sh` (creates `dist/Shush!.app`, ad hoc signed); run: `open "dist/Shush!.app"`
- Tests: `swift test` (inner loop and full gate; the whole suite runs in under a second)
- Read-only device check: `"dist/Shush!.app/Contents/MacOS/MacMicMute" --list-inputs`
- Environment variables: `.env.example` (only `ENVIRONMENT=development`; the app reads none)
- Production: the user's own Mac, installed at `/Applications/Shush!.app` (see Release)
- App icon: `./scripts/generate-icon.sh` renders `Resources/Shush.icns` from `Resources/Shush-preview.png`

## Code Layout

- `Sources/MicMuteCore`: testable logic (mute controller, menu and badge presentation, shortcuts, saved preferences)
- `Sources/MacMicMute`: AppKit app and Core Audio I/O (`AppMain.swift`, `CoreAudioInputDevices.swift`)
- `Tests/MicMuteCoreTests`: Swift Testing suites; Core Audio is faked through `InputDeviceControlling`
- Saved preferences follow the `UserDefaults` store pattern of `KeyboardShortcutStore` (in `KeyboardShortcut.swift`) and `InputExclusionStore`; tests get a throwaway suite from `isolatedDefaults()` in `Tests/MicMuteCoreTests/IsolatedDefaults.swift`

## Conventions

- Changing a device's mute or volume during manual testing affects the user's real microphones. Check with `--list-inputs` first and leave every input as it was found
- Don't quit, relaunch or replace the installed Shush while the user is recording or on a call

## Release

- Version: `CFBundleShortVersionString` in `Resources/Info.plist` (`MAJOR.MINOR`). `CFBundleVersion` in the same file is an integer build number, raised by 1 in the same `release:` commit
- Install after the release commit: run `./scripts/build-app.sh`, quit the running Shush (its quit handler restores any mute it applied), move the old `/Applications/Shush!.app` to the Trash so it can be recovered, copy `dist/Shush!.app` to `/Applications` with `ditto`, then open it and check `--list-inputs` from the installed copy

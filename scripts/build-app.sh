#!/bin/sh
set -eu

project_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$project_root"

swift build -c release "$@"
binary_directory=$(swift build -c release --show-bin-path "$@")
app_directory="$project_root/dist/Shush!.app"

mkdir -p "$app_directory/Contents/MacOS"
mkdir -p "$app_directory/Contents/Resources"
cp "$project_root/Resources/Info.plist" "$app_directory/Contents/Info.plist"
cp "$project_root/Resources/Shush.icns" "$app_directory/Contents/Resources/Shush.icns"
cp "$binary_directory/MacMicMute" "$app_directory/Contents/MacOS/MacMicMute"
codesign --force --sign - "$app_directory"

echo "$app_directory"

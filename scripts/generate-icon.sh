#!/bin/sh
set -eu

project_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
temporary_directory=$(mktemp -d)
trap 'rm -rf "$temporary_directory"' EXIT

module_cache="${TMPDIR:-/private/tmp}/shush-icon-module-cache"
mkdir -p "$module_cache"
swiftc -module-cache-path "$module_cache" \
    "$project_root/scripts/render-app-icon.swift" -o "$temporary_directory/render-icon"
master="$project_root/Resources/Shush-preview.png"
"$temporary_directory/render-icon" "$master"

iconset="$temporary_directory/Shush.iconset"
mkdir -p "$iconset"
for entry in \
    '16 icon_16x16.png' \
    '32 icon_16x16@2x.png' \
    '32 icon_32x32.png' \
    '64 icon_32x32@2x.png' \
    '128 icon_128x128.png' \
    '256 icon_128x128@2x.png' \
    '256 icon_256x256.png' \
    '512 icon_256x256@2x.png' \
    '512 icon_512x512.png' \
    '1024 icon_512x512@2x.png'; do
    set -- $entry
    sips -z "$1" "$1" "$master" --out "$iconset/$2" >/dev/null
done

iconutil -c icns -o "$project_root/Resources/Shush.icns" "$iconset"
echo "$project_root/Resources/Shush.icns"

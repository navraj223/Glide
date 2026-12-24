#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out="${1:-$PWD/build}"
cache="${CLANG_MODULE_CACHE_PATH:-$TMPDIR/GlideModuleCache}"
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
app="$out/Glide.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$temp/Glide.iconset"
cp Info.plist "$app/Contents/"
swiftc -module-cache-path "$cache" Tools/Icon.swift -o "$temp/icon"
"$temp/icon" "$temp/Glide.iconset" "$app/Contents/Resources/Glide.icns"
swiftc -swift-version 5 -target arm64-apple-macos14 -module-cache-path "$cache" -O *.swift -o "$app/Contents/MacOS/Glide"
codesign --force --sign - --identifier local.navraj.glide "$app"
codesign --verify --deep --strict --verbose=2 "$app"

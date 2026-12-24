#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out="${1:-$PWD/build}"
if [[ "$out" != /* ]]; then out="$PWD/$out"; fi
if [[ "$(uname -s)" != Darwin ]]; then echo "Glide requires macOS." >&2; exit 1; fi
if ! xcrun --find swiftc >/dev/null 2>&1; then
    echo "Install the Apple Command Line Tools with: xcode-select --install" >&2; exit 1
fi
cache="${CLANG_MODULE_CACHE_PATH:-$TMPDIR/GlideModuleCache}"
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
app="$out/Glide.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$temp/Glide.iconset"
cp Info.plist "$app/Contents/"
swiftc -module-cache-path "$cache" Tools/Icon.swift -o "$temp/icon"
"$temp/icon" "$temp/Glide.iconset" "$app/Contents/Resources/Glide.icns"
for architecture in arm64 x86_64; do
    swiftc -swift-version 5 -target "${architecture}-apple-macos14" -module-cache-path "$cache" -O *.swift -o "$temp/Glide-$architecture"
done
xcrun lipo -create "$temp/Glide-arm64" "$temp/Glide-x86_64" -output "$app/Contents/MacOS/Glide"
xcrun lipo "$app/Contents/MacOS/Glide" -verify_arch arm64 x86_64
codesign --force --sign - --identifier local.navraj.glide "$app"
codesign --verify --deep --strict --verbose=2 "$app"

printf "\nBuilt %s\n" "$app"

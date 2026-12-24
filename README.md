# Glide

Glide is a menu bar utility for Apple silicon Macs running macOS 14 or later. Tested on a MacBook Pro with an Apple M1 chip running macOS 26.3.2. It controls the active audio output and the built-in display.

## Use

1. If Glide is already running, click its three vertical sliders in the menu bar. Otherwise, open Glide.app from its permanent location.
2. Choose Open Accessibility Settings, then enable Glide under System Settings → Privacy & Security → Accessibility. Authenticate if prompted. Glide checks for approval automatically. If it stays disconnected, quit and reopen the same copy.
3. Hold **Option** and swipe vertically with two fingers to change volume. Hold **Control** instead to change screen brightness. Swipe up to increase and down to decrease. Lift your fingers before going back to normal scrolling.
4. Click the current key and choose Record shortcut to press a key or combination. Release all modifiers to save a modifier-only combination. Escape cancels. Reset shortcuts restores Option and Control without changing other settings. Regular keys retain their usual actions, so modifiers are recommended. Use the menu bar icon to change the keys, adjust sensitivity, reverse direction, toggle the on-screen meter, pause gestures, or enable Open at login. Assigning the same key to both controls swaps them. Done hides the window. Quit Glide stops the app.

If Control-scroll is already assigned to Accessibility Zoom, select another key in Glide. Switches and preferences are local to this Mac. Open at login is off by default. To remove Glide, turn off Open at login, quit the app, remove its entry from Accessibility and move the app to Trash.

## Scope and limitations

Glide subscribes only to scroll events and reads modifiers carried by each event. For custom keys it checks the assigned key state during scrolling. Recording is local to the active settings window. It does not subscribe to global keyboard events, record input or contact any server. The macOS Accessibility permission itself is broader than the features Glide uses. Precise scrolling on some touch mice may also activate the shortcuts. Inertial scrolling does not change levels. The minimum screen brightness is 3% to keep the display visible. Swiping volume up while muted raises it from zero.

Audio devices with fixed output (some HDMI and USB devices) may show Unavailable. Brightness uses the macOS private DisplayServices framework. Apple may change it in a future macOS update. This build is signed locally, without Apple notarization. Moving or rebuilding Glide may require fresh permission.

## Build and test

This repository contains the Swift source, icon generation, property list and tests. From the repository root, with Xcode installed, use the following commands.

```sh
./build.sh
swiftc Gestures.swift Hardware.swift Tests/main.swift -o /tmp/GlideTests
/tmp/GlideTests
```

The build produces build/Glide.app. The checks use synthetic scroll samples and mock hardware endpoints. They do not change device settings.

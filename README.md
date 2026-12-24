# Glide

Glide is a lightweight macOS menu bar app for adjusting volume and display brightness by holding a key and swiping vertically with two fingers on your trackpad.

## Requirements

- macOS 14 (Sonoma) or later.
- Apple silicon (M-series) or Intel Mac. The build creates a universal macOS app with both architectures. Gesture handling and the built-in display have been tested on an M1 MacBook Pro; Intel runtime testing is still pending.
- A trackpad or other device that sends precise scrolling events.
- A built-in display supported by macOS brightness control and an audio output with adjustable system volume.
- Accessibility permission to intercept the modified scrolling gestures.

Glide runs locally and does not require an account, an internet connection after building, or any additional paid software.

## Install and run

### Option A — download the prebuilt app

[Download Glide for macOS (universal ZIP)](downloads/Glide-macOS-universal.zip). On GitHub, open the link and click **Download raw file**, then extract the ZIP archive. Drag `Glide.app` into your Applications folder, then open the app. If macOS warns that the locally signed app cannot be verified, use the source-build option below. Do not disable Gatekeeper.

### Option B — build it yourself

Open the Terminal app (Applications → Utilities → Terminal). Install Apple's free Command Line Tools if you do not already have them:

```sh
xcode-select --install
```

Wait for installation to finish. Full Xcode is also supported. Clone the repository (if it is private, you need GitHub access; you can also download the source ZIP via **Code → Download ZIP**):

```sh
git clone https://github.com/navraj223/Glide.git
cd Glide
./build.sh
```

The build creates and locally signs `build/Glide.app`. Open the Applications folder in Finder and drag the built app into it, then launch it. Or use:

```sh
open build/Glide.app
```

Keep one copy in a stable location. If you move or rebuild Glide later, macOS may require Accessibility approval again.

### First launch — enable gestures

1. Open Glide. Look for the three-slider icon in the menu bar.
2. Click **Open Accessibility Settings…** in Glide's window.
3. In **System Settings → Privacy & Security → Accessibility**, turn on Glide. Authenticate with Touch ID or your password if asked.
4. Return to Glide. The status should change to **Active** within a few seconds.
5. Click **Done** to hide the settings window, and try a modified swipe in another app.

Glide does not need Screen Recording, Full Disk Access, or administrator privileges. The operating system may ask an administrator to authorize its Accessibility access.

## Default shortcuts

| Hold down | Swipe up with two fingers | Swipe down with two fingers |
| --- | --- | --- |
| Option (⌥) | Increase volume | Decrease volume |
| Control (⌃) | Increase brightness | Decrease brightness |

Release your fingers and the key to resume ordinary scrolling. Momentum scrolling will not continue changing the level after lifting your fingers.

## Customize

Click the three-slider menu bar icon anytime.

- **Volume / Brightness:** choose one of the suggested modifier keys or select **Record shortcut…**, press your preferred key or combination and release the modifiers. Escape cancels recording. If both controls are assigned the same shortcut, their assignments swap.
- **Reset shortcuts:** restores Option and Control; your other preferences stay unchanged.
- **Sensitivity:** adjust the amount the level changes per swipe.
- **Reverse swipe direction:** swap up and down.
- **Show level on screen:** toggle the percentage overlay.
- **Open at login:** automatically start Glide when you sign in.
- **Enable gestures:** pause and resume the controls. **Quit Glide** exits the utility.

Regular keys retain their ordinary typing or shortcut actions, so modifier-only shortcuts are recommended.

## Troubleshooting

- **Accessibility is already on, but Glide says Setup needed:** quit Glide, open System Settings → Privacy & Security → Accessibility, select its old entry and remove it using the minus button. Click plus and add the exact copy of `Glide.app` you intend to run. Enable its switch, then reopen that copy. Local ad-hoc signatures change on rebuild.
- **Status is Active, but brightness doesn't change:** ensure the built-in screen is active; external monitors are not supported. The hardware brightness API is private and may differ between Mac models or operating system releases. If it is unavailable, Glide displays a message.
- **Volume doesn't change:** some external HDMI/USB audio devices have fixed output volume. Choose an output with adjustable volume in System Settings → Sound.
- **Control-scroll zooms the screen:** choose a different modifier in Glide if you use macOS Accessibility Zoom or another app with conflicting shortcuts.
- **Swiping is too fast, slow or inverted:** adjust Sensitivity or Reverse swipe direction in Glide.
- **Glide doesn't appear in the menu bar:** launch the app again, then check that macOS has not hidden the icon behind other menu bar items.

## Build and test

```sh
./build.sh
xcrun lipo -archs build/Glide.app/Contents/MacOS/Glide
swiftc Gestures.swift Hardware.swift Tests/main.swift -o /tmp/GlideTests
/tmp/GlideTests
```

The architecture check should show `x86_64 arm64` (order may vary). The synthetic gesture and mock hardware tests do not change your actual audio or brightness.

## Privacy and limitations

Glide subscribes only to scrolling events, reads their modifiers and checks the state of assigned custom keys when scrolling. Shortcut recording is local to the active settings window. It does not subscribe to global keyboard events, record input, or contact a server. Preferences remain on your Mac. Accessibility permission itself is broader than the portions Glide uses. Precise scrolling on some touch mice may also activate the shortcuts.

Brightness uses Apple's private DisplayServices framework and is limited to the built-in display. macOS updates may affect its availability. Glide is locally signed, not Apple-notarized.

To uninstall, disable Open at login, quit Glide, remove its Accessibility entry and move the app to Trash.

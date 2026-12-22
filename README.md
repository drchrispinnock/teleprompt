<p align="center"><img src="Resources/AppIcon.png" width="160" alt="Teleprompter app icon: a script panel under a camera lens"></p>

# Teleprompter

A small macOS menu-bar teleprompter that floats at the top-centre of the built-in display, directly under the camera, so you keep eye contact on video calls while reading.

## Build & run

```sh
swift run                  # run from source
./scripts/make-app.sh      # build build/Teleprompter.app (copy to /Applications if you like)
```

Requires macOS 14+ and Xcode / Swift 6 toolchain.

The app icon is drawn in `Resources/AppIcon.svg`. After changing it, run `swift scripts/make-icon.swift` to regenerate `Resources/AppIcon.png` and `Resources/AppIcon.icns`.

## Controls

Global hotkeys (work while your call app is focused):

| Keys | Action |
|---|---|
| ⌃⌥Space | Play / pause |
| ⌃⌥↑ / ⌃⌥↓ | Faster / slower |
| ⌃⌥R | Back to top |
| ⌃⌥H | Hide / show the prompter |

When the prompter window is focused: Space, ↑/↓ (speed), ←/→ (step a line), Esc (pause), R (top), E (edit), ⌘= / ⌘− (text size). Trackpad scrolling moves through the script manually. Hover over the window for on-screen controls.

The menu bar icon has Edit Script, Open Script File (.txt, .md, .rtf, .docx), Move Under Camera, background opacity, and width (Standard 560 up to Extra Wide 1200).

Drag the window to move it and drag its edges to resize. Its position, text, speed and size are remembered.

The window asks macOS to exclude it from screen sharing and recordings (`NSWindow.sharingType = .none`). This works for `screencapture` and CoreGraphics-based capture. Some ScreenCaptureKit-based apps on recent macOS versions may ignore it, so check with your call app before relying on it.

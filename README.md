<p align="center"><img src="Resources/AppIcon.png" width="160" alt="Teleprompter app icon: a script panel under a camera lens"></p>

# Teleprompter

A small macOS menu-bar teleprompter that floats at the top-centre of the built-in display, directly under the camera, so you keep eye contact on video calls while reading.

## Build & run

```sh
swift run                  # run from source
./scripts/make-app.sh      # build build/Teleprompter.app (copy to /Applications if you like)
```

The script makes a universal (Apple Silicon + Intel) app and `build/Teleprompter-<version>.zip`. These environment variables configure it:

| Variable | Purpose |
|---|---|
| `VERSION` | Version shown to users (default `1.0`) |
| `BUILD` | Build number, which Sparkle compares to find newer versions (default: git commit count) |
| `SIGN_IDENTITY` | Codesigning identity, e.g. `Developer ID Application: …` (default: ad-hoc) |
| `NOTARY_PROFILE` | Notarize and staple, using a profile saved with `xcrun notarytool store-credentials` (default: skip) |
| `SPARKLE_FEED_URL`, `SPARKLE_PUBLIC_KEY` | Turn on auto-updates; set both or neither |

An ad-hoc signed app is fine on the Mac that built it. On other Macs, Gatekeeper blocks a downloaded copy unless it is signed with a Developer ID and notarized, so set both `SIGN_IDENTITY` and `NOTARY_PROFILE` for those.

### Auto-updates

[Sparkle](https://sparkle-project.org) is bundled but off by default: without a feed URL and key there is no update menu item and no network access. To turn it on:

1. Run `.build/artifacts/sparkle/Sparkle/bin/generate_keys --account teleprompter` once. It keeps the private key in your Keychain and prints the public key. Back the private key up.
2. Build with `SPARKLE_FEED_URL` (the https address of your `appcast.xml`) and `SPARKLE_PUBLIC_KEY` set.
3. Put the release zip in an empty folder and run `.build/artifacts/sparkle/Sparkle/bin/generate_appcast --account teleprompter --download-url-prefix https://github.com/drchrispinnock/teleprompt/releases/download/v<version>/ <folder>`.
4. Attach the zip and `appcast.xml` to a GitHub release tagged `v<version>`. Every release needs an `appcast.xml`, because the feed address points to the latest one.

Commit before building a release: the default build number is the commit count, and Sparkle only offers higher ones.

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

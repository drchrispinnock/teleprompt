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

### Releasing

```sh
./scripts/release.sh --dry-run 1.1        # everything except publishing
./scripts/release.sh 1.1 notes.md         # publish v1.1 (notes file optional)
```

Commit and push first. The script builds, signs, notarizes, writes a signed `appcast.xml` and publishes both files as a GitHub release. It sets the feed URL and public key itself, and stops before building if something is wrong, such as uncommitted changes, an existing version or a missing key.

A Mac used for releases needs the Developer ID certificate, a notarytool profile named `teleprompter`, the Sparkle private key (`generate_keys --account teleprompter -f <backup file>`, in `.build/artifacts/sparkle/Sparkle/bin`) and a logged-in `gh`.

### Auto-updates

The app updates itself with [Sparkle](https://sparkle-project.org), reading `appcast.xml` from the latest GitHub release. So every release needs an `appcast.xml`, and its build number (the commit count) must be higher than the last. Builds made with `make-app.sh` alone have updates off: no update menu item and no network access.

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

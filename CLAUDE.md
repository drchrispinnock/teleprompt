# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A macOS (14+) menu-bar teleprompter written in Swift (AppKit + SwiftUI) as a Swift Package executable — there is no Xcode project. A borderless floating panel sits at the top-centre of the built-in display, just under the camera/notch.

## Commands

```sh
swift build                 # debug build
swift run                   # build and launch (menu-bar app; quit via its menu or `pkill Teleprompter`)
./scripts/make-app.sh       # release build wrapped as build/Teleprompter.app (LSUIElement) plus a zip; env vars in README
./scripts/release.sh --dry-run 1.1   # full release build without publishing; drop --dry-run to publish publicly
```

There are no tests or linter configured yet.

## Releases

`scripts/release.sh` publishes to GitHub Releases, where installed copies look for updates. Test it with `--dry-run`; without that flag it publishes immediately, with no prompt.

Things installed copies depend on, so don't change them casually:
- The bundle ID `com.chrispinnock.teleprompter`: settings are stored under it.
- `SPARKLE_PUBLIC_KEY` and the feed URL in `release.sh`: both are baked into each release.
- The build number is the git commit count and must keep rising, so don't squash or rewrite `main`'s history.

## Architecture

- `main.swift` — boots `NSApplication` with `.accessory` activation policy (no Dock icon, so the app never steals focus from the video-call app).
- `PrompterModel` — the single `@MainActor ObservableObject` holding the script, speed (points/sec), font size, opacity and scroll `offset`. It owns the scroll timer and persists settings to `UserDefaults`. The view reports `contentHeight` and `viewportHeight` back to it, and these determine `maxOffset` (where scrolling stops).
- `PrompterView` — renders the script by applying `-offset` to a `Text`, rather than using a `ScrollView`, so scrolling is driven entirely by the model. It also has the hover-revealed control bar.
- `AppDelegate` — owns everything AppKit: the `PrompterPanel` (an `NSPanel` subclass that overrides `canBecomeKey` so a borderless window can take keyboard input), positioning under the camera, the status-bar menu, the editor window, and both input paths:
  - **Global hotkeys** (⌃⌥ + Space/↑/↓/R/H) via `HotKeys.swift`, which wraps Carbon `RegisterEventHotKey`. This is deliberate: it needs no Accessibility permission, unlike `NSEvent` global monitors.
  - **Local monitors** for key and scroll-wheel events, which handle shortcuts only when the event's window is the panel.
- `Updater` — wraps Sparkle; its initialiser returns nil (no menu item, no network) unless Info.plist has `SUFeedURL` and `SUPublicEDKey`, which `make-app.sh` writes from env vars. The script embeds `Sparkle.framework` and signs nested code inside-out. Hardened runtime is only enabled with a real signing identity, because library validation rejects an ad-hoc signed framework.
- `EditorView` — a SwiftUI `TextEditor` bound directly to `model.text`, plus file import through `NSAttributedString`, which auto-detects txt/rtf/docx.

Key panel behaviours to preserve when changing `buildPanel()`: `.nonactivatingPanel` (clicks don't activate the app), `.canJoinAllSpaces` + `.fullScreenAuxiliary` (visible over full-screen calls), and `sharingType = .none`, which hides the panel from screen capture. One consequence is that `screencapture` can't show the panel, so check its placement with `CGWindowListCopyWindowInfo` instead. The camera screen is found with `CGDisplayIsBuiltin`, and the top edge is `min(visibleFrame.maxY, frame.maxY - safeAreaInsets.top)`.

The package uses Swift 6 tools with `swiftLanguageModes: [.v5]`. Top-level code in `main.swift` is wrapped in `MainActor.assumeIsolated` because `AppDelegate` is `@MainActor`.

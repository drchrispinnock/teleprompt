import AppKit
import Sparkle

/// Wraps Sparkle. Updates are off unless the bundle's Info.plist has both a feed URL and a public key
/// (see scripts/make-app.sh), so `swift run` and builds without a feed never contact a server.
@MainActor
final class Updater {
    private let controller: SPUStandardUpdaterController

    init?() {
        guard Self.isConfigured("SUFeedURL"), Self.isConfigured("SUPublicEDKey") else { return nil }
        controller = SPUStandardUpdaterController(
            startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil
        )
    }

    /// Targets Sparkle's controller directly, so it disables the item while a check is in progress.
    func makeMenuItem() -> NSMenuItem {
        let item = NSMenuItem(
            title: "Check for Updates…",
            action: #selector(SPUStandardUpdaterController.checkForUpdates(_:)),
            keyEquivalent: ""
        )
        item.target = controller
        return item
    }

    private static func isConfigured(_ key: String) -> Bool {
        let value = Bundle.main.object(forInfoDictionaryKey: key) as? String
        return !(value ?? "").isEmpty
    }
}

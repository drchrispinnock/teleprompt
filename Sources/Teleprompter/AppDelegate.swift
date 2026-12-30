import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Borderless panels refuse key status by default; we need it for in-window keyboard shortcuts.
final class PrompterPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let model = PrompterModel()
    private let updater = Updater()
    private var panel: PrompterPanel!
    private var editorWindow: NSWindow?
    private var statusItem: NSStatusItem!
    private var playMenuItem: NSMenuItem!
    private var showMenuItem: NSMenuItem!
    private var opacityMenu: NSMenu!
    private var widthMenu: NSMenu!

    private static let frameAutosaveName = "PrompterPanelFrame"
    private static let defaultSize = NSSize(width: 560, height: 160)
    private static let widthPresets: [(name: String, width: CGFloat)] = [
        ("Standard", defaultSize.width), ("Wide", 760), ("Wider", 960), ("Extra Wide", 1200),
    ]

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildPanel()
        buildStatusItem()
        installLocalEventMonitors()
        registerHotKeys()
        panel.orderFrontRegardless()
    }

    // MARK: Panel

    private func buildPanel() {
        panel = PrompterPanel(
            contentRect: NSRect(origin: .zero, size: Self.defaultSize),
            styleMask: [.borderless, .nonactivatingPanel, .resizable],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .statusBar
        // Visible on every Space and over full-screen apps (e.g. a full-screen Zoom call).
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.minSize = NSSize(width: 240, height: 80)
        // Ask the window server to leave this window out of screen shares and recordings.
        panel.sharingType = .none

        let host = NSHostingView(rootView: PrompterView(
            model: model,
            onEdit: { [weak self] in self?.showEditor() },
            onHide: { [weak self] in self?.togglePanel() }
        ))
        panel.contentView = host

        if !panel.setFrameUsingName(Self.frameAutosaveName) {
            centerUnderCamera(size: Self.defaultSize)
        }
        panel.setFrameAutosaveName(Self.frameAutosaveName)
    }

    /// The camera lives at the top-centre of the built-in display, so prefer that screen.
    private var cameraScreen: NSScreen? {
        NSScreen.screens.first { screen in
            guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
            else { return false }
            return CGDisplayIsBuiltin(id) != 0
        } ?? NSScreen.main
    }

    private func centerUnderCamera(size: NSSize? = nil) {
        guard let screen = cameraScreen else { return }
        let size = size ?? panel.frame.size
        // Just below the menu bar / notch. safeAreaInsets covers the notch when the menu bar auto-hides.
        let top = min(screen.visibleFrame.maxY, screen.frame.maxY - screen.safeAreaInsets.top)
        let origin = NSPoint(x: screen.frame.midX - size.width / 2, y: top - size.height - 2)
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
    }

    /// Resizes about the panel's centre, keeping its top edge in place. The frame autosave persists the result.
    private func setPanelWidth(_ width: CGFloat) {
        var frame = panel.frame
        let midX = frame.midX
        frame.size.width = width
        if let visible = (panel.screen ?? cameraScreen)?.visibleFrame {
            frame.size.width = min(width, visible.width)
            frame.origin.x = min(max(midX - frame.width / 2, visible.minX), visible.maxX - frame.width)
        } else {
            frame.origin.x = midX - frame.width / 2
        }
        panel.setFrame(frame, display: true)
    }

    private func togglePanel() {
        if panel.isVisible {
            model.pause()
            panel.orderOut(nil)
        } else {
            panel.orderFrontRegardless()
        }
    }

    // MARK: Editor

    private func showEditor() {
        model.pause()
        if editorWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 560, height: 480),
                styleMask: [.titled, .closable, .resizable, .miniaturizable],
                backing: .buffered,
                defer: false
            )
            window.title = "Teleprompter Script"
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: EditorView(
                model: model,
                onDone: { [weak self] in self?.editorWindow?.close() }
            ))
            window.center()
            editorWindow = window
        }
        NSApp.activate()
        editorWindow?.makeKeyAndOrderFront(nil)
    }

    // MARK: Menu bar

    private func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "text.viewfinder", accessibilityDescription: "Teleprompter")

        let menu = NSMenu()
        menu.delegate = self
        playMenuItem = item("Play", #selector(menuTogglePlay), "⌃⌥Space")
        menu.addItem(playMenuItem)
        menu.addItem(item("Back to Top", #selector(menuRestart), "⌃⌥R"))
        menu.addItem(item("Faster", #selector(menuFaster), "⌃⌥↑"))
        menu.addItem(item("Slower", #selector(menuSlower), "⌃⌥↓"))
        menu.addItem(.separator())
        menu.addItem(item("Edit Script…", #selector(menuEdit)))
        menu.addItem(item("Open Script File…", #selector(menuOpenFile)))
        menu.addItem(.separator())
        showMenuItem = item("Hide Prompter", #selector(menuTogglePanel), "⌃⌥H")
        menu.addItem(showMenuItem)
        menu.addItem(item("Move Under Camera", #selector(menuRecenter)))

        let opacityItem = NSMenuItem(title: "Background", action: nil, keyEquivalent: "")
        opacityMenu = NSMenu()
        for value in [0.5, 0.65, 0.8, 0.9, 1.0] {
            let entry = item("\(Int(value * 100))%", #selector(menuSetOpacity(_:)))
            entry.representedObject = value
            opacityMenu.addItem(entry)
        }
        opacityItem.submenu = opacityMenu
        menu.addItem(opacityItem)

        let widthItem = NSMenuItem(title: "Width", action: nil, keyEquivalent: "")
        widthMenu = NSMenu()
        for preset in Self.widthPresets {
            let entry = item("\(preset.name) (\(Int(preset.width)))", #selector(menuSetWidth(_:)))
            entry.representedObject = preset.width
            widthMenu.addItem(entry)
        }
        widthItem.submenu = widthMenu
        menu.addItem(widthItem)

        menu.addItem(.separator())
        if let updater { menu.addItem(updater.makeMenuItem()) }
        menu.addItem(item("Quit Teleprompter", #selector(menuQuit)))
        statusItem.menu = menu
    }

    /// Hotkey hints go in the title: they're global Carbon hotkeys, not menu key equivalents.
    private func item(_ title: String, _ action: Selector, _ hint: String? = nil) -> NSMenuItem {
        let menuItem = NSMenuItem(title: hint.map { "\(title)    \($0)" } ?? title, action: action, keyEquivalent: "")
        menuItem.target = self
        return menuItem
    }

    func menuWillOpen(_ menu: NSMenu) {
        playMenuItem.title = (model.isPlaying ? "Pause" : "Play") + "    ⌃⌥Space"
        showMenuItem.title = (panel.isVisible ? "Hide Prompter" : "Show Prompter") + "    ⌃⌥H"
        for entry in opacityMenu.items {
            let value = entry.representedObject as? Double ?? -1
            entry.state = abs(value - model.backgroundOpacity) < 0.01 ? .on : .off
        }
        for entry in widthMenu.items {
            let value = entry.representedObject as? CGFloat ?? -1
            entry.state = abs(value - panel.frame.width) < 0.5 ? .on : .off
        }
    }

    @objc private func menuTogglePlay() { model.togglePlay() }
    @objc private func menuRestart() { model.restart() }
    @objc private func menuFaster() { model.faster() }
    @objc private func menuSlower() { model.slower() }
    @objc private func menuEdit() { showEditor() }
    @objc private func menuTogglePanel() { togglePanel() }
    @objc private func menuQuit() { NSApp.terminate(nil) }
    @objc private func menuSetOpacity(_ sender: NSMenuItem) {
        if let value = sender.representedObject as? Double { model.backgroundOpacity = value }
    }
    @objc private func menuSetWidth(_ sender: NSMenuItem) {
        if let width = sender.representedObject as? CGFloat { setPanelWidth(width) }
    }
    @objc private func menuRecenter() {
        centerUnderCamera()
        panel.orderFrontRegardless()
    }
    @objc private func menuOpenFile() {
        showEditor()
        if let text = EditorView.chooseScriptFile() { model.text = text }
    }

    // MARK: Keyboard & trackpad

    private func registerHotKeys() {
        let hotKeys = HotKeys.shared
        hotKeys.register(keyCode: kVK_Space) { [weak self] in self?.model.togglePlay() }
        hotKeys.register(keyCode: kVK_UpArrow) { [weak self] in self?.model.faster() }
        hotKeys.register(keyCode: kVK_DownArrow) { [weak self] in self?.model.slower() }
        hotKeys.register(keyCode: kVK_ANSI_R) { [weak self] in self?.model.restart() }
        hotKeys.register(keyCode: kVK_ANSI_H) { [weak self] in self?.togglePanel() }
    }

    /// Shortcuts that apply only while the prompter panel itself is focused.
    private func installLocalEventMonitors() {
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === self.panel else { return event }
            return self.handlePanelKey(event) ? nil : event
        }
        NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self, event.window === self.panel else { return event }
            let scale: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 12
            self.model.nudge(by: -event.scrollingDeltaY * scale)
            return nil
        }
    }

    private func handlePanelKey(_ event: NSEvent) -> Bool {
        let command = event.modifierFlags.contains(.command)
        let line = CGFloat(model.fontSize * 1.2)
        switch Int(event.keyCode) {
        case kVK_Space: model.togglePlay()
        case kVK_UpArrow: model.faster()
        case kVK_DownArrow: model.slower()
        case kVK_LeftArrow: model.nudge(by: -line)
        case kVK_RightArrow: model.nudge(by: line)
        case kVK_Escape: model.pause()
        case kVK_ANSI_R where !command: model.restart()
        case kVK_ANSI_E where !command: showEditor()
        case kVK_ANSI_Equal where command: model.biggerText()
        case kVK_ANSI_Minus where command: model.smallerText()
        default: return false
        }
        return true
    }
}

import SwiftUI
import AppKit

@main
struct LaunchyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            SettingsView()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private let store = SettingsStore.shared

    func applicationDidFinishLaunching(_ notification: Notification) {
        store.applyDockPolicy()

        setupMenuBar(visible: store.settings.showMenuBarIcon)
        setupHotkey()

        WheelWindowController.shared.onOpenSettingsRequested = {
            SettingsWindowController.shared.show()
        }

        store.onShortcutChanged = { newShortcut in
            HotkeyManager.shared.register(shortcut: newShortcut)
        }
        store.onMenuBarVisibilityChanged = { [weak self] visible in
            self?.setupMenuBar(visible: visible)
        }

        // Open Settings automatically on first launch or if wheel is empty so user sees Launchy immediately
        let launchedFlagKey = "LaunchyHasLaunchedBefore"
        if !UserDefaults.standard.bool(forKey: launchedFlagKey) {
            UserDefaults.standard.set(true, forKey: launchedFlagKey)
            SettingsWindowController.shared.show()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            SettingsWindowController.shared.show()
        }
        return true
    }

    private func setupHotkey() {
        HotkeyManager.shared.onHotkeyPressed = {
            WheelWindowController.shared.toggle()
        }
        HotkeyManager.shared.onPrimaryModifierReleased = {
            WheelWindowController.shared.handleModifierReleased()
        }
        HotkeyManager.shared.register(shortcut: store.settings.shortcut)
    }

    private func setupMenuBar(visible: Bool) {
        if !visible {
            if let statusItem {
                NSStatusBar.system.removeStatusItem(statusItem)
                self.statusItem = nil
            }
            return
        }

        if statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            if let button = item.button {
                button.image = createMenuBarIcon()
                button.image?.isTemplate = true
                button.toolTip = "Launchy (\(store.settings.shortcut.displayString))"
            }
            item.menu = buildStatusMenu()
            self.statusItem = item
        } else {
            statusItem?.menu = buildStatusMenu()
        }
    }

    private func buildStatusMenu() -> NSMenu {
        let menu = NSMenu()

        let showItem = NSMenuItem(
            title: "Show Wheel (\(store.settings.shortcut.displayString))",
            action: #selector(showWheelAction),
            keyEquivalent: ""
        )
        showItem.target = self
        menu.addItem(showItem)

        let modeTitle = store.settings.displayMode == .userDefined
            ? "Switch to Running Apps Mode"
            : "Switch to User-Defined Mode"
        let modeItem = NSMenuItem(
            title: modeTitle,
            action: #selector(toggleDisplayModeAction),
            keyEquivalent: ""
        )
        modeItem.target = self
        menu.addItem(modeItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(
            title: "Settings…",
            action: #selector(openSettingsAction),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit Launchy",
            action: #selector(quitAction),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        return menu
    }

    @objc private func showWheelAction() {
        WheelWindowController.shared.show()
    }

    @objc private func toggleDisplayModeAction() {
        store.settings.displayMode.toggle()
        statusItem?.menu = buildStatusMenu()
    }

    @objc private func openSettingsAction() {
        SettingsWindowController.shared.show()
    }

    @objc private func quitAction() {
        NSApp.terminate(nil)
    }

    private func createMenuBarIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            let center = NSPoint(x: rect.midX, y: rect.midY)
            let outerR: CGFloat = 7.2
            let innerR: CGFloat = 3.2

            let donut = NSBezierPath()
            donut.appendArc(withCenter: center, radius: outerR, startAngle: 0, endAngle: 360)
            donut.appendArc(withCenter: center, radius: innerR, startAngle: 360, endAngle: 0, clockwise: true)
            donut.windingRule = .evenOdd
            NSColor.labelColor.setFill()
            donut.fill()

            // Highlight dot at upper-right wedge like Launchy's icon
            let dotCenter = NSPoint(x: center.x + 3.7, y: center.y + 3.7)
            let dot = NSBezierPath(ovalIn: NSRect(x: dotCenter.x - 1.5, y: dotCenter.y - 1.5, width: 3.0, height: 3.0))
            NSColor.controlBackgroundColor.setFill()
            dot.fill()
            return true
        }
        image.isTemplate = true
        return image
    }
}

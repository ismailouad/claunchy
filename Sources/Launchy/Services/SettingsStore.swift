import Foundation
import Combine
import AppKit
import ServiceManagement

@MainActor
final class SettingsStore: ObservableObject {
    static let shared = SettingsStore()

    @Published var settings: AppSettings {
        didSet {
            if !isLoading {
                save()
                if oldValue.shortcut != settings.shortcut {
                    onShortcutChanged?(settings.shortcut)
                }
                if oldValue.showInDock != settings.showInDock {
                    applyDockPolicy()
                }
                if oldValue.showMenuBarIcon != settings.showMenuBarIcon {
                    onMenuBarVisibilityChanged?(settings.showMenuBarIcon)
                }
                if oldValue.launchAtLogin != settings.launchAtLogin {
                    applyLaunchAtLogin(settings.launchAtLogin)
                }
            }
        }
    }

    @Published var items: [LaunchItem] {
        didSet {
            if !isLoading {
                save()
            }
        }
    }

    var onShortcutChanged: ((ShortcutDefinition) -> Void)?
    var onMenuBarVisibilityChanged: ((Bool) -> Void)?

    private var isLoading = false
    private let configURL: URL

    init(configURL: URL? = nil) {
        if let configURL {
            self.configURL = configURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
            let dir = appSupport.appendingPathComponent("Launchy", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            self.configURL = dir.appendingPathComponent("config.json")
        }

        self.settings = AppSettings()
        self.items = []
        load()
    }

    func load() {
        isLoading = true
        defer { isLoading = false }

        if FileManager.default.fileExists(atPath: configURL.path),
           let data = try? Data(contentsOf: configURL),
           let decoded = try? JSONDecoder().decode(LaunchyConfigurationBackup.self, from: data) {
            self.settings = decoded.settings
            self.items = decoded.items
        } else {
            self.settings = AppSettings()
            self.items = Self.discoverDefaultItems()
            save()
        }
    }

    func save() {
        let backup = LaunchyConfigurationBackup(
            version: 1,
            settings: settings,
            items: items
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(backup) {
            try? data.write(to: configURL, options: .atomic)
        }
    }

    func addItems(from urls: [URL]) {
        for url in urls {
            guard let item = LaunchItem.from(url: url) else { continue }
            if !items.contains(where: { $0.path == item.path }) {
                items.append(item)
            }
        }
    }

    func removeItem(id: UUID) {
        items.removeAll { $0.id == id }
    }

    func updateItem(_ updated: LaunchItem) {
        guard let index = items.firstIndex(where: { $0.id == updated.id }) else { return }
        items[index] = updated
    }

    func moveItem(id: UUID, direction: Int) {
        guard let index = items.firstIndex(where: { $0.id == id }), !items.isEmpty else { return }
        let count = items.count
        let targetIndex = (index + direction + count) % count
        guard targetIndex != index else { return }
        let element = items.remove(at: index)
        items.insert(element, at: targetIndex)
    }

    func reorderItem(from sourceIndex: Int, to destinationIndex: Int) {
        guard items.indices.contains(sourceIndex),
              items.indices.contains(destinationIndex),
              sourceIndex != destinationIndex else { return }
        let moved = items.remove(at: sourceIndex)
        items.insert(moved, at: destinationIndex)
    }

    func resetToDefaults() {
        settings = AppSettings()
        items = Self.discoverDefaultItems()
    }

    func exportBackup(to url: URL) throws {
        let backup = LaunchyConfigurationBackup(version: 1, settings: settings, items: items)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(backup)
        try data.write(to: url, options: .atomic)
    }

    func importBackup(from url: URL) throws {
        let data = try Data(contentsOf: url)
        let decoded = try JSONDecoder().decode(LaunchyConfigurationBackup.self, from: data)
        isLoading = true
        self.settings = decoded.settings
        self.items = decoded.items
        isLoading = false
        save()
        onShortcutChanged?(settings.shortcut)
        applyDockPolicy()
        onMenuBarVisibilityChanged?(settings.showMenuBarIcon)
    }

    func applyDockPolicy() {
        let policy: NSApplication.ActivationPolicy = settings.showInDock ? .regular : .accessory
        if NSApp != nil {
            NSApp.setActivationPolicy(policy)
        }
    }

    private func applyLaunchAtLogin(_ enabled: Bool) {
        guard Bundle.main.bundlePath.hasSuffix(".app") else { return }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            // Silently ignore in dev/ad-hoc environments if LaunchServices rejects registration
        }
    }

    static func discoverDefaultItems() -> [LaunchItem] {
        let candidatePaths = [
            "/System/Library/CoreServices/Finder.app",
            "/Applications/Safari.app",
            "/System/Applications/Utilities/Terminal.app",
            "/System/Applications/Notes.app",
            "/System/Applications/Messages.app",
            "/System/Applications/Calendar.app",
            "/System/Applications/Music.app",
            "/System/Applications/System Settings.app"
        ]

        var discovered: [LaunchItem] = []
        for path in candidatePaths {
            let url = URL(fileURLWithPath: path)
            if let item = LaunchItem.from(url: url) {
                discovered.append(item)
            }
        }
        return discovered
    }
}

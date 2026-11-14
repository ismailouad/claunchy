import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct GeneralSettingsView: View {
    @ObservedObject var store: SettingsStore
    @State private var statusMessage: String?
    @State private var showResetConfirm = false

    var body: some View {
        Form {
            Section("Placement & Behavior") {
                Picker("Wheel position", selection: $store.settings.wheelPosition) {
                    ForEach(WheelPosition.allCases) { pos in
                        Text(pos.rawValue).tag(pos)
                    }
                }
                .pickerStyle(.radioGroup)

                Picker("Default display mode", selection: $store.settings.displayMode) {
                    ForEach(DisplayMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }

                Toggle("Remember last switched mode", isOn: $store.settings.rememberLastMode)
            }

            Section("After Launching") {
                Toggle("Hide other applications on launch", isOn: $store.settings.hideOtherAppsOnLaunch)
                Toggle("Hide app if already active (toggle)", isOn: $store.settings.toggleActiveAppToHide)
            }

            Section("System Integration") {
                Toggle("Launch at login", isOn: $store.settings.launchAtLogin)
                Toggle("Show menu bar icon", isOn: $store.settings.showMenuBarIcon)
                Toggle("Show icon in Dock", isOn: $store.settings.showInDock)
            }

            Section("Configuration Backup") {
                HStack(spacing: 12) {
                    Button("Export Configuration…") {
                        exportConfig()
                    }
                    Button("Import Configuration…") {
                        importConfig()
                    }
                    Spacer()
                    Button("Reset Defaults", role: .destructive) {
                        showResetConfirm = true
                    }
                }

                if let statusMessage {
                    Text(statusMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("General")
        .confirmationDialog(
            "Reset all Launchy settings and wheel items to defaults?",
            isPresented: $showResetConfirm,
            titleVisibility: .visible
        ) {
            Button("Reset to Defaults", role: .destructive) {
                store.resetToDefaults()
                statusMessage = "Configuration reset to defaults."
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func exportConfig() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "launchy-config.json"
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try store.exportBackup(to: url)
                statusMessage = "Exported to \(url.lastPathComponent)."
            } catch {
                statusMessage = "Export failed: \(error.localizedDescription)"
            }
        }
    }

    private func importConfig() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try store.importBackup(from: url)
                statusMessage = "Imported \(url.lastPathComponent)."
            } catch {
                statusMessage = "Import failed: \(error.localizedDescription)"
            }
        }
    }
}

import SwiftUI

enum SettingsTab: String, Hashable, CaseIterable {
    case general = "General"
    case wheel = "Wheel launcher"
    case shortcuts = "Shortcuts"
    case about = "About"

    var icon: String {
        switch self {
        case .general: return "gearshape"
        case .wheel: return "circle.grid.cross"
        case .shortcuts: return "command"
        case .about: return "info.circle"
        }
    }
}

struct SettingsView: View {
    @ObservedObject var store = SettingsStore.shared
    @ObservedObject var runningMonitor = RunningAppsMonitor.shared
    @State private var selectedTab: SettingsTab = .wheel

    var body: some View {
        NavigationSplitView {
            List(selection: $selectedTab) {
                Section {
                    Label(SettingsTab.general.rawValue, systemImage: SettingsTab.general.icon)
                        .tag(SettingsTab.general)
                    Label(SettingsTab.wheel.rawValue, systemImage: SettingsTab.wheel.icon)
                        .tag(SettingsTab.wheel)
                    Label(SettingsTab.shortcuts.rawValue, systemImage: SettingsTab.shortcuts.icon)
                        .tag(SettingsTab.shortcuts)
                }

                Section("Other") {
                    Label(SettingsTab.about.rawValue, systemImage: SettingsTab.about.icon)
                        .tag(SettingsTab.about)
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 170, ideal: 190, max: 220)
        } detail: {
            switch selectedTab {
            case .general:
                GeneralSettingsView(store: store)
            case .wheel:
                WheelSettingsView(store: store, runningMonitor: runningMonitor)
            case .shortcuts:
                ShortcutsSettingsView(store: store)
            case .about:
                AboutSettingsView()
            }
        }
        .frame(minWidth: 680, minHeight: 540)
    }
}

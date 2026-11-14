import SwiftUI

struct ShortcutsSettingsView: View {
    @ObservedObject var store: SettingsStore

    var body: some View {
        Form {
            Section("Global Activation") {
                LabeledContent("Open Wheel Shortcut") {
                    ShortcutRecorderView(shortcut: $store.settings.shortcut)
                }

                Picker("Trigger behavior", selection: $store.settings.triggerBehavior) {
                    ForEach(TriggerBehavior.allCases) { behavior in
                        Text(behavior.rawValue).tag(behavior)
                    }
                }
            }

            Section("Wheel Keyboard Navigation") {
                Picker("A–Z Letter keys", selection: $store.settings.letterKeyBehavior) {
                    ForEach(LetterKeyBehavior.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    shortcutRow(keys: "←  →  ↑  ↓", description: "Navigate clockwise / counter-clockwise")
                    shortcutRow(keys: "A … Z", description: "Jump to app or item starting with letter")
                    shortcutRow(keys: "1 … 9", description: "Quick launch item by slot position")
                    shortcutRow(keys: "[  /  ]  or  ⇥", description: "Switch between User-defined and Running apps")
                    shortcutRow(keys: "↩  or  Space", description: "Launch or activate selected item")
                    shortcutRow(keys: "⎋", description: "Dismiss wheel and restore previous app")
                    shortcutRow(keys: "⌘ ,", description: "Open Settings")
                }
                .padding(.vertical, 4)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Shortcuts")
    }

    @ViewBuilder
    private func shortcutRow(keys: String, description: String) -> some View {
        HStack {
            Text(keys)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
                .frame(minWidth: 110, alignment: .leading)
            Text(description)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            Spacer()
        }
    }
}

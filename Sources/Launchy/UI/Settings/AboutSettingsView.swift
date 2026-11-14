import SwiftUI
import AppKit

struct AboutSettingsView: View {
    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }

    var body: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(nsImage: NSApp.applicationIconImage ?? NSImage())
                .resizable()
                .frame(width: 84, height: 84)
                .shadow(color: .black.opacity(0.18), radius: 8, y: 4)

            VStack(spacing: 4) {
                Text("Launchy")
                    .font(.system(size: 22, weight: .bold))
                Text("Radial Dock & App Switcher — Version \(appVersion)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 8) {
                tipRow(icon: "command", text: "Press your global shortcut (default ⌥Space) anywhere to open the radial wheel.")
                tipRow(icon: "character.textbox", text: "Use Arrow keys, A–Z letters, or 1–9 for instant keyboard selection.")
                tipRow(icon: "arrow.left.arrow.right", text: "Press [ or ] (or Tab) while open to switch between Custom and Running apps.")
                tipRow(icon: "square.and.arrow.down", text: "Drag apps, folders, or files onto the wheel in Settings to customize your ring.")
            }
            .padding(16)
            .frame(maxWidth: 440)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))

            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle("About")
    }

    @ViewBuilder
    private func tipRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13))
                .foregroundStyle(Color.accentColor)
                .frame(width: 20)
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
    }
}

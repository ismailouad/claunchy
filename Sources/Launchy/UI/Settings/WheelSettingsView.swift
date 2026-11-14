import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct WheelSettingsView: View {
    @ObservedObject var store: SettingsStore
    @ObservedObject var runningMonitor: RunningAppsMonitor

    @State private var selectedItemID: UUID?
    @State private var isDropTargeted = false
    @State private var draggedItemID: UUID?

    private var displayedItems: [LaunchItem] {
        switch store.settings.displayMode {
        case .userDefined:
            return store.items
        case .runningApps:
            return runningMonitor.runningLaunchItems()
        }
    }

    private var selectedPreset: WheelSizePreset? {
        WheelSizePreset.matching(diameter: store.settings.wheelSize)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                // Header: Display mode + quick actions
                HStack {
                    Picker("Display mode", selection: $store.settings.displayMode) {
                        ForEach(DisplayMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .frame(maxWidth: 320)

                    Spacer()

                    if store.settings.displayMode == .userDefined {
                        Button {
                            openFilePicker()
                        } label: {
                            Label("Add Items…", systemImage: "plus")
                        }
                    }

                    Button {
                        WheelWindowController.shared.show()
                    } label: {
                        Label("Preview", systemImage: "play.circle")
                    }
                }
                .padding(.horizontal, 4)

                // Interactive Radial Wheel Designer
                wheelDesignerCard

                // Appearance & Sizing Controls
                Form {
                    Section("Menu Appearance") {
                        LabeledContent("Size preset") {
                            Picker("", selection: Binding(
                                get: { selectedPreset ?? .medium },
                                set: { preset in
                                    store.settings.wheelSize = preset.diameter
                                }
                            )) {
                                ForEach(WheelSizePreset.allCases) { preset in
                                    Text(preset.rawValue).tag(preset)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(maxWidth: 280)
                        }

                        LabeledContent("Menu size") {
                            HStack(spacing: 10) {
                                Slider(value: $store.settings.wheelSize, in: 180...460, step: 5)
                                Text("\(Int(store.settings.wheelSize)) pt")
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                                    .frame(width: 52, alignment: .trailing)
                            }
                        }

                        LabeledContent("Icon size") {
                            HStack(spacing: 10) {
                                Slider(value: $store.settings.iconSize, in: 28...64, step: 2)
                                Text("\(Int(store.settings.iconSize)) pt")
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                                    .frame(width: 52, alignment: .trailing)
                            }
                        }

                        LabeledContent("Center deadzone") {
                            HStack(spacing: 10) {
                                Slider(value: $store.settings.deadzoneRadius, in: 16...80, step: 2)
                                Text("\(Int(store.settings.deadzoneRadius)) pt")
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                                    .frame(width: 52, alignment: .trailing)
                            }
                        }

                        Picker("Theme", selection: $store.settings.theme) {
                            ForEach(WheelTheme.allCases) { theme in
                                Text(theme.rawValue).tag(theme)
                            }
                        }
                    }

                    Section("Visuals & Feedback") {
                        Toggle("Show item names", isOn: $store.settings.showAppNames)
                        Toggle("Show running app indicators", isOn: $store.settings.showRunningIndicators)
                        Toggle("Show A–Z key badges", isOn: $store.settings.showShortcutBadges)
                        Toggle("Haptic feedback on selection", isOn: $store.settings.hapticFeedback)
                    }
                }
                .formStyle(.grouped)
            }
            .padding(16)
        }
        .navigationTitle("Wheel Launcher")
    }

    @ViewBuilder
    private var wheelDesignerCard: some View {
        let previewSize: CGFloat = 250
        let outerR = previewSize / 2.0
        let innerR = previewSize * 0.23
        let orbitR = (outerR + innerR) / 2.0
        let center = CGPoint(x: previewSize / 2.0, y: previewSize / 2.0)
        let items = displayedItems

        VStack(spacing: 10) {
            ZStack {
                GlassBackdropView(
                    cornerRadius: outerR,
                    theme: store.settings.theme,
                    clearStyle: true
                )
                .frame(width: previewSize, height: previewSize)
                .mask(
                    DonutMaskShape(innerRadius: innerR, outerRadius: outerR)
                        .fill(style: FillStyle(eoFill: true))
                )
                .overlay(
                    Circle()
                        .strokeBorder(
                            isDropTargeted ? Color.accentColor : Color.white.opacity(0.45),
                            lineWidth: isDropTargeted ? 2.5 : 1.1
                        )
                )
                .overlay(
                    Circle()
                        .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.9)
                        .frame(width: innerR * 2, height: innerR * 2)
                )
                .shadow(color: .black.opacity(0.14), radius: 12, y: 4)

                // Center Add / Info Button
                if store.settings.displayMode == .userDefined {
                    Button {
                        openFilePicker()
                    } label: {
                        ZStack {
                            Circle()
                                .fill(Color(nsColor: .controlBackgroundColor))
                                .frame(width: innerR * 1.35, height: innerR * 1.35)
                                .overlay(
                                    Circle()
                                        .strokeBorder(
                                            style: StrokeStyle(lineWidth: 1.2, dash: [4, 3])
                                        )
                                        .foregroundStyle(isDropTargeted ? Color.accentColor : .secondary.opacity(0.5))
                                )
                            VStack(spacing: 2) {
                                Image(systemName: "plus")
                                    .font(.system(size: 16, weight: .semibold))
                                Text("Add")
                                    .font(.system(size: 9, weight: .medium))
                            }
                            .foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                    .help("Add apps, files, or folders")
                } else {
                    VStack(spacing: 2) {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 14))
                        Text("Live")
                            .font(.system(size: 9, weight: .medium))
                    }
                    .foregroundStyle(.secondary)
                }

                // Items around the ring
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    let pos = WheelGeometry.itemPosition(
                        index: index,
                        count: items.count,
                        radius: orbitR,
                        center: center
                    )
                    let isSelected = selectedItemID == item.id

                    designerItemButton(item: item, index: index, isSelected: isSelected)
                        .position(x: pos.x, y: pos.y)
                }
            }
            .frame(width: previewSize, height: previewSize)
            .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                handleDrop(providers: providers)
            }

            Text(
                store.settings.displayMode == .userDefined
                    ? "Drag apps, files, or folders onto the wheel to add. Click an icon to configure or reorder."
                    : "Showing currently running applications (dynamically updated)."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.55))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func designerItemButton(item: LaunchItem, index: Int, isSelected: Bool) -> some View {
        let isEditable = store.settings.displayMode == .userDefined

        Button {
            if isEditable {
                selectedItemID = (selectedItemID == item.id) ? nil : item.id
            }
        } label: {
            ZStack(alignment: .bottomTrailing) {
                Image(nsImage: IconLoader.shared.icon(for: item.path, size: 48))
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 36, height: 36)
                    .padding(4)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(isSelected ? Color.accentColor.opacity(0.22) : .clear)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 1.5)
                    )

                if runningMonitor.isRunning(item) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 6, height: 6)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 0.8))
                        .offset(x: -2, y: -2)
                }
            }
        }
        .buttonStyle(.plain)
        .help(item.name)
        .onDrag {
            draggedItemID = item.id
            return NSItemProvider(object: item.id.uuidString as NSString)
        }
        .onDrop(of: [.text], isTargeted: nil) { _ in
            guard isEditable,
                  let draggedID = draggedItemID,
                  let fromIdx = store.items.firstIndex(where: { $0.id == draggedID }),
                  let toIdx = store.items.firstIndex(where: { $0.id == item.id }) else {
                return false
            }
            withAnimation(.easeInOut(duration: 0.15)) {
                store.reorderItem(from: fromIdx, to: toIdx)
            }
            draggedItemID = nil
            return true
        }
        .popover(
            isPresented: Binding(
                get: { isEditable && selectedItemID == item.id },
                set: { open in if !open && selectedItemID == item.id { selectedItemID = nil } }
            ),
            arrowEdge: .trailing
        ) {
            ItemInspectorPopover(
                item: item,
                onSave: { updated in
                    store.updateItem(updated)
                },
                onMove: { direction in
                    store.moveItem(id: item.id, direction: direction)
                },
                onRemove: {
                    selectedItemID = nil
                    store.removeItem(id: item.id)
                }
            )
        }
    }

    private func openFilePicker() {
        let panel = NSOpenPanel()
        panel.title = "Add Applications, Files, or Folders to Wheel"
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.treatsFilePackagesAsDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications")

        if panel.runModal() == .OK {
            store.addItems(from: panel.urls)
        }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        guard store.settings.displayMode == .userDefined else { return false }
        var handled = false
        for provider in providers {
            if provider.canLoadObject(ofClass: URL.self) {
                handled = true
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    guard let url else { return }
                    Task { @MainActor in
                        store.addItems(from: [url])
                    }
                }
            }
        }
        return handled
    }
}

private struct ItemInspectorPopover: View {
    @State private var draft: LaunchItem
    @State private var argumentsText: String
    @State private var showAdvanced: Bool = false

    let onSave: (LaunchItem) -> Void
    let onMove: (Int) -> Void
    let onRemove: () -> Void

    init(
        item: LaunchItem,
        onSave: @escaping (LaunchItem) -> Void,
        onMove: @escaping (Int) -> Void,
        onRemove: @escaping () -> Void
    ) {
        _draft = State(initialValue: item)
        _argumentsText = State(initialValue: item.customArguments.joined(separator: " "))
        _showAdvanced = State(initialValue: !item.customArguments.isEmpty || item.hideOtherAppsOnLaunch != nil || item.customKey != nil)
        self.onSave = onSave
        self.onMove = onMove
        self.onRemove = onRemove
    }

    var body: some View {
        VStack(spacing: 12) {
            Image(nsImage: IconLoader.shared.icon(for: draft.path, size: 56))
                .resizable()
                .interpolation(.high)
                .frame(width: 56, height: 56)

            TextField("Name", text: $draft.name)
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.center)
                .font(.headline)
                .onChange(of: draft.name) { _, _ in
                    onSave(draft)
                }

            Text(draft.path)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)

            HStack(spacing: 8) {
                Button {
                    onMove(-1)
                } label: {
                    Label("Back", systemImage: "arrow.counterclockwise")
                }
                .controlSize(.small)

                Button {
                    onMove(1)
                } label: {
                    Label("Forward", systemImage: "arrow.clockwise")
                }
                .controlSize(.small)

                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([draft.url])
                } label: {
                    Image(systemName: "folder")
                }
                .controlSize(.small)
                .help("Reveal in Finder")
            }

            Divider()

            Toggle("Advanced options", isOn: $showAdvanced)
                .toggleStyle(.switch)
                .font(.subheadline)

            if showAdvanced {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Key (A–Z)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        TextField("Auto", text: Binding(
                            get: { draft.customKey ?? "" },
                            set: { newVal in
                                let filtered = String(newVal.filter { $0.isLetter }.prefix(1)).uppercased()
                                draft.customKey = filtered.isEmpty ? nil : filtered
                                onSave(draft)
                            }
                        ))
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 56)
                        .multilineTextAlignment(.center)
                    }

                    if draft.kind == .application {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Launch arguments")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            TextField("e.g. --incognito", text: $argumentsText)
                                .textFieldStyle(.roundedBorder)
                                .font(.caption)
                                .onChange(of: argumentsText) { _, newValue in
                                    draft.customArguments = Self.parseArguments(newValue)
                                    onSave(draft)
                                }
                        }
                    }

                    Picker("Hide others", selection: Binding(
                        get: {
                            switch draft.hideOtherAppsOnLaunch {
                            case .none: return 0
                            case .some(true): return 1
                            case .some(false): return 2
                            }
                        },
                        set: { val in
                            switch val {
                            case 1: draft.hideOtherAppsOnLaunch = true
                            case 2: draft.hideOtherAppsOnLaunch = false
                            default: draft.hideOtherAppsOnLaunch = nil
                            }
                            onSave(draft)
                        }
                    )) {
                        Text("Default").tag(0)
                        Text("Always").tag(1)
                        Text("Never").tag(2)
                    }
                    .font(.caption)
                }
                .padding(8)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
            }

            Button(role: .destructive, action: onRemove) {
                Text("Remove from Wheel")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
        }
        .padding(14)
        .frame(width: 245)
    }

    private static func parseArguments(_ input: String) -> [String] {
        var args: [String] = []
        var current = ""
        var inQuotes = false
        for ch in input {
            if ch == "\"" {
                inQuotes.toggle()
            } else if ch.isWhitespace && !inQuotes {
                if !current.isEmpty {
                    args.append(current)
                    current = ""
                }
            } else {
                current.append(ch)
            }
        }
        if !current.isEmpty {
            args.append(current)
        }
        return args
    }
}

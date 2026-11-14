import SwiftUI
import AppKit

struct DonutMaskShape: Shape {
    var innerRadius: CGFloat
    var outerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        path.addEllipse(in: CGRect(
            x: center.x - outerRadius,
            y: center.y - outerRadius,
            width: outerRadius * 2,
            height: outerRadius * 2
        ))
        path.addEllipse(in: CGRect(
            x: center.x - innerRadius,
            y: center.y - innerRadius,
            width: innerRadius * 2,
            height: innerRadius * 2
        ))
        return path
    }
}

struct WedgeSectorShape: Shape {
    var innerRadius: CGFloat
    var outerRadius: CGFloat
    var startClockRadians: Double
    var endClockRadians: Double

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        // Convert clockwise-from-12-o'clock radians to SwiftUI coordinates (0 at 3 o'clock, increasing clockwise)
        let startAngle = Angle.radians(startClockRadians - .pi / 2)
        let endAngle = Angle.radians(endClockRadians - .pi / 2)

        var path = Path()
        path.addArc(
            center: center,
            radius: outerRadius,
            startAngle: startAngle,
            endAngle: endAngle,
            clockwise: false
        )
        path.addArc(
            center: center,
            radius: innerRadius,
            startAngle: endAngle,
            endAngle: startAngle,
            clockwise: true
        )
        path.closeSubpath()
        return path
    }
}

@MainActor
final class WheelViewModel: ObservableObject {
    @Published var selectedIndex: Int? = nil
    @Published var isAppearing: Bool = false
    @Published var modeBannerText: String? = nil
    @Published var activeMode: DisplayMode = .userDefined
}

struct WheelView: View {
    @ObservedObject var viewModel: WheelViewModel
    @ObservedObject var store: SettingsStore
    @ObservedObject var runningMonitor: RunningAppsMonitor

    var onSelectAndLaunch: (Int) -> Void
    var onDismiss: () -> Void
    var onSwitchMode: () -> Void
    var onOpenSettings: () -> Void
    var onHideApp: (LaunchItem) -> Void
    var onQuitApp: (LaunchItem) -> Void
    var onRevealInFinder: (LaunchItem) -> Void
    var onRemoveCustomItem: (LaunchItem) -> Void

    private var activeMode: DisplayMode {
        viewModel.activeMode
    }

    private var items: [LaunchItem] {
        switch viewModel.activeMode {
        case .userDefined:
            return store.items
        case .runningApps:
            return runningMonitor.runningLaunchItems()
        }
    }

    private var wheelDiameter: CGFloat {
        CGFloat(store.settings.wheelSize)
    }

    private var outerRadius: CGFloat {
        wheelDiameter / 2.0
    }

    private var innerRadius: CGFloat {
        max(CGFloat(store.settings.deadzoneRadius), wheelDiameter * 0.19)
    }

    private var iconOrbitRadius: CGFloat {
        (innerRadius + outerRadius) / 2.0
    }

    private var iconDimension: CGFloat {
        let maxFit = (outerRadius - innerRadius) * 0.78
        return min(CGFloat(store.settings.iconSize), maxFit)
    }

    private var canvasSize: CGFloat {
        wheelDiameter + 84
    }

    private var labelSpaceHeight: CGFloat {
        44
    }

    private var colorSchemeOverride: ColorScheme? {
        switch store.settings.theme {
        case .system: return nil
        case .dark: return .dark
        case .light: return .light
        }
    }

    private var outerGlassRimGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color.white.opacity(0.70),
                Color.white.opacity(0.16),
                Color.white.opacity(0.42)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var innerGlassRimGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color.white.opacity(0.32),
                Color.white.opacity(0.12),
                Color.white.opacity(0.54)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                // Soft ambient shadow ring
                Circle()
                    .fill(Color.black.opacity(0.001))
                    .frame(width: wheelDiameter, height: wheelDiameter)
                    .shadow(color: .black.opacity(0.26), radius: 22, x: 0, y: 10)

                // Native Liquid Glass Donut Backdrop
                GlassBackdropView(
                    cornerRadius: outerRadius,
                    theme: store.settings.theme,
                    clearStyle: true,
                    interactive: true
                )
                .frame(width: wheelDiameter, height: wheelDiameter)
                .mask(
                    DonutMaskShape(innerRadius: innerRadius, outerRadius: outerRadius)
                        .fill(style: FillStyle(eoFill: true))
                )

                // Subtle optical refractive sheen across the glass ring
                DonutMaskShape(innerRadius: innerRadius, outerRadius: outerRadius)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.20),
                                Color.white.opacity(0.03),
                                Color.clear,
                                Color.white.opacity(0.08)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        style: FillStyle(eoFill: true)
                    )
                    .frame(width: wheelDiameter, height: wheelDiameter)
                    .allowsHitTesting(false)

                // Specular beveled outer & inner glass rims
                Circle()
                    .strokeBorder(outerGlassRimGradient, lineWidth: 1.25)
                    .frame(width: wheelDiameter, height: wheelDiameter)

                Circle()
                    .strokeBorder(innerGlassRimGradient, lineWidth: 1.0)
                    .frame(width: innerRadius * 2, height: innerRadius * 2)

                // Highlighted Active Glass Wedge Sector
                if let idx = viewModel.selectedIndex, items.indices.contains(idx) {
                    let span = WheelGeometry.sectorSpan(count: items.count)
                    let centerAngle = WheelGeometry.clockAngle(forIndex: idx, count: items.count)
                    let startAngle = centerAngle - span / 2.0
                    let endAngle = centerAngle + span / 2.0

                    if items.count == 1 {
                        DonutMaskShape(innerRadius: innerRadius + 2, outerRadius: outerRadius - 2)
                            .fill(Color.white.opacity(0.20), style: FillStyle(eoFill: true))
                            .frame(width: wheelDiameter, height: wheelDiameter)
                    } else {
                        WedgeSectorShape(
                            innerRadius: innerRadius + 2,
                            outerRadius: outerRadius - 2,
                            startClockRadians: startAngle,
                            endClockRadians: endAngle
                        )
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color.white.opacity(0.18),
                                    Color.accentColor.opacity(0.24)
                                ],
                                center: .center,
                                startRadius: innerRadius,
                                endRadius: outerRadius
                            )
                        )
                        .overlay(
                            WedgeSectorShape(
                                innerRadius: innerRadius + 2,
                                outerRadius: outerRadius - 2,
                                startClockRadians: startAngle,
                                endClockRadians: endAngle
                            )
                            .stroke(Color.white.opacity(0.55), lineWidth: 1.1)
                        )
                        .frame(width: wheelDiameter, height: wheelDiameter)
                        .animation(.easeOut(duration: 0.12), value: idx)
                    }
                }

                // Center Hub
                centerHubView

                // Wheel Item Icons
                if items.isEmpty {
                    emptyWheelOverlay
                } else {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        wheelItemView(item: item, index: index)
                    }
                }
            }
            .frame(width: canvasSize, height: canvasSize)
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let location):
                    let center = CGPoint(x: canvasSize / 2.0, y: canvasSize / 2.0)
                    let hovered = WheelGeometry.index(
                        at: location,
                        center: center,
                        count: items.count,
                        deadzoneRadius: CGFloat(store.settings.deadzoneRadius),
                        maxRadius: outerRadius + 48
                    )
                    if hovered != viewModel.selectedIndex {
                        viewModel.selectedIndex = hovered
                        if hovered != nil && store.settings.hapticFeedback {
                            NSHapticFeedbackManager.defaultPerformer.perform(
                                .alignment,
                                performanceTime: .now
                            )
                        }
                    }
                case .ended:
                    break
                }
            }
            .onTapGesture {
                if let idx = viewModel.selectedIndex, items.indices.contains(idx) {
                    onSelectAndLaunch(idx)
                } else if items.isEmpty {
                    onOpenSettings()
                } else {
                    onDismiss()
                }
            }

            // Bottom Floating Label Pill
            bottomInfoPill
                .frame(height: labelSpaceHeight)
        }
        .padding(.vertical, 6)
        .scaleEffect(viewModel.isAppearing ? 1.0 : 0.88)
        .opacity(viewModel.isAppearing ? 1.0 : 0.0)
        .animation(.spring(response: 0.20, dampingFraction: 0.78), value: viewModel.isAppearing)
        .preferredColorScheme(colorSchemeOverride)
    }

    @ViewBuilder
    private var centerHubView: some View {
        let hubDiameter = max(24, innerRadius * 0.64)
        ZStack {
            GlassBackdropView(
                cornerRadius: hubDiameter / 2.0,
                theme: store.settings.theme,
                clearStyle: true
            )
            .frame(width: hubDiameter, height: hubDiameter)
            .clipShape(Circle())
            .overlay(
                Circle()
                    .strokeBorder(innerGlassRimGradient, lineWidth: 1.0)
            )
            .shadow(color: .black.opacity(0.18), radius: 6, y: 2)

            if let idx = viewModel.selectedIndex, items.indices.contains(idx) {
                let item = items[idx]
                Image(nsImage: IconLoader.shared.icon(for: item.path, size: 48))
                    .resizable()
                    .interpolation(.high)
                    .frame(
                        width: max(18, innerRadius * 0.44),
                        height: max(18, innerRadius * 0.44)
                    )
                    .transition(.scale.combined(with: .opacity))
            } else {
                Button(action: onSwitchMode) {
                    Image(systemName: activeMode == .userDefined ? "circle.grid.cross.fill" : "bolt.circle.fill")
                        .font(.system(size: max(11, innerRadius * 0.26), weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Click or press [ / ] to switch mode")
            }
        }
        .animation(.easeOut(duration: 0.14), value: viewModel.selectedIndex)
    }

    @ViewBuilder
    private var emptyWheelOverlay: some View {
        VStack(spacing: 6) {
            Text(activeMode == .runningApps ? "No Running Apps" : "Wheel Is Empty")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)
            Text(activeMode == .runningApps ? "Press [ or ] for Custom Apps" : "Click or press ⌘, to add apps")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    @ViewBuilder
    private func wheelItemView(item: LaunchItem, index: Int) -> some View {
        let center = CGPoint(x: canvasSize / 2.0, y: canvasSize / 2.0)
        let pos = WheelGeometry.itemPosition(
            index: index,
            count: items.count,
            radius: iconOrbitRadius,
            center: center
        )
        let isSelected = viewModel.selectedIndex == index
        let isRunning = runningMonitor.isRunning(item)

        ZStack {
            Image(nsImage: IconLoader.shared.icon(for: item.path, size: 64))
                .resizable()
                .interpolation(.high)
                .frame(width: iconDimension, height: iconDimension)
                .scaleEffect(isSelected ? 1.2 : 1.0)
                .shadow(
                    color: .black.opacity(isSelected ? 0.35 : 0.18),
                    radius: isSelected ? 8 : 3,
                    y: isSelected ? 4 : 1
                )
                .animation(.spring(response: 0.18, dampingFraction: 0.72), value: isSelected)

            if store.settings.showRunningIndicators && isRunning {
                Circle()
                    .fill(Color.green)
                    .frame(width: 6, height: 6)
                    .overlay(
                        Circle()
                            .strokeBorder(Color.white.opacity(0.9), lineWidth: 1)
                    )
                    .shadow(color: Color.green.opacity(0.7), radius: 3)
                    .offset(y: iconDimension * 0.56)
            }

            if store.settings.showShortcutBadges, let ch = item.triggerCharacter {
                Text(String(ch).uppercased())
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(Color.black.opacity(0.65), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.25), lineWidth: 0.5))
                    .offset(x: iconDimension * 0.36, y: -iconDimension * 0.36)
            }
        }
        .position(x: pos.x, y: pos.y)
        .contextMenu {
            Button("Open \(item.name)") {
                onSelectAndLaunch(index)
            }
            if item.kind == .application && isRunning {
                Divider()
                Button("Hide \(item.name)") {
                    onHideApp(item)
                }
                Button("Quit \(item.name)") {
                    onQuitApp(item)
                }
            }
            Divider()
            Button("Reveal in Finder") {
                onRevealInFinder(item)
            }
            if activeMode == .userDefined {
                Button("Remove from Wheel", role: .destructive) {
                    onRemoveCustomItem(item)
                }
            }
            Divider()
            Button("Settings…") {
                onOpenSettings()
            }
        }
    }

    @ViewBuilder
    private var bottomInfoPill: some View {
        if let idx = viewModel.selectedIndex,
           items.indices.contains(idx),
           store.settings.showAppNames {
            let item = items[idx]
            let isRunning = runningMonitor.isRunning(item)

            HStack(spacing: 6) {
                if isRunning {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 6, height: 6)
                } else if item.kind != .application {
                    Image(systemName: item.kind.badgeSymbol)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Text(item.name)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)

                if !item.customArguments.isEmpty {
                    Image(systemName: "terminal")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                GlassBackdropView(
                    cornerRadius: 16,
                    theme: store.settings.theme,
                    clearStyle: true
                )
                .clipShape(Capsule())
            )
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.42), lineWidth: 0.9))
            .shadow(color: .black.opacity(0.20), radius: 8, y: 3)
            .transition(.opacity.combined(with: .scale(scale: 0.94)))
        } else if let banner = viewModel.modeBannerText {
            Text(banner)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    GlassBackdropView(
                        cornerRadius: 12,
                        theme: store.settings.theme,
                        clearStyle: true
                    )
                    .clipShape(Capsule())
                )
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.32), lineWidth: 0.7))
        } else {
            HStack(spacing: 6) {
                Text(activeMode.shortLabel)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                Text("•")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                Text("[ ] switch")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(
                GlassBackdropView(
                    cornerRadius: 12,
                    theme: store.settings.theme,
                    clearStyle: true
                )
                .clipShape(Capsule())
            )
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.26), lineWidth: 0.6))
        }
    }
}

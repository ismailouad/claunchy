import AppKit
import SwiftUI
import Carbon.HIToolbox

@MainActor
final class WheelWindowController {
    static let shared = WheelWindowController()

    private let store = SettingsStore.shared
    private let runningMonitor = RunningAppsMonitor.shared
    private let viewModel = WheelViewModel()

    private var panel: WheelPanel?
    private var hostingView: NSHostingView<WheelView>?
    private var previousFrontmostApp: NSRunningApplication?
    private var shownAt: Date?
    private var didConsumeHoldRelease = false
    private var dismissObserver: NSObjectProtocol?
    private var resignKeyObserver: NSObjectProtocol?
    private var globalMouseObserver: Any?
    private var idleCleanupWorkItem: DispatchWorkItem?

    var onOpenSettingsRequested: (() -> Void)?

    var isVisible: Bool {
        panel?.isVisible ?? false
    }

    private init() {
        dismissObserver = NotificationCenter.default.addObserver(
            forName: .launchyDismissRequested,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.dismiss(restorePreviousApp: true)
            }
        }
    }

    func toggle() {
        if isVisible {
            dismiss(restorePreviousApp: true)
        } else {
            show()
        }
    }

    func show() {
        idleCleanupWorkItem?.cancel()
        idleCleanupWorkItem = nil

        runningMonitor.refresh()
        previousFrontmostApp = NSWorkspace.shared.frontmostApplication
        if previousFrontmostApp?.processIdentifier == ProcessInfo.processInfo.processIdentifier {
            previousFrontmostApp = nil
        }

        viewModel.activeMode = store.settings.displayMode
        viewModel.selectedIndex = nil
        viewModel.modeBannerText = nil
        viewModel.isAppearing = false
        shownAt = Date()
        didConsumeHoldRelease = false

        let canvasSize = CGFloat(store.settings.wheelSize) + 84
        let totalHeight = canvasSize + 56
        let frame = computeFrame(width: canvasSize, height: totalHeight)

        if panel == nil {
            let newPanel = WheelPanel(contentRect: frame)
            newPanel.onKeyAction = { [weak self] event in
                self?.handleKeyEvent(event) ?? false
            }
            let rootView = makeWheelView()
            let hosting = NSHostingView(rootView: rootView)
            hosting.frame = NSRect(origin: .zero, size: frame.size)
            hosting.autoresizingMask = [.width, .height]
            newPanel.contentView = hosting
            self.panel = newPanel
            self.hostingView = hosting

            resignKeyObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.didResignKeyNotification,
                object: newPanel,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.isVisible else { return }
                    // Dismiss if user switched to another application
                    if NSApp.keyWindow == nil {
                        self.dismiss(restorePreviousApp: false)
                    }
                }
            }
        } else {
            panel?.setFrame(frame, display: true)
            hostingView?.frame = NSRect(origin: .zero, size: frame.size)
        }

        NSApp.activate()
        panel?.makeKeyAndOrderFront(nil)
        installOutsideClickMonitor()

        DispatchQueue.main.async { [weak self] in
            self?.viewModel.isAppearing = true
        }
    }

    func dismiss(restorePreviousApp: Bool) {
        guard let panel, panel.isVisible else { return }
        removeOutsideClickMonitor()
        viewModel.isAppearing = false
        panel.orderOut(nil)

        if restorePreviousApp, let prev = previousFrontmostApp, !prev.isTerminated {
            prev.activate()
        }
        previousFrontmostApp = nil
        shownAt = nil
        scheduleIdleCleanup()
    }

    private func scheduleIdleCleanup() {
        idleCleanupWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !(self.panel?.isVisible ?? false) else { return }
            if let resignKeyObserver = self.resignKeyObserver {
                NotificationCenter.default.removeObserver(resignKeyObserver)
                self.resignKeyObserver = nil
            }
            self.panel?.contentView = nil
            self.panel = nil
            self.hostingView = nil
        }
        idleCleanupWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 15.0, execute: work)
    }

    func handleModifierReleased() {
        guard isVisible, !didConsumeHoldRelease else { return }
        let behavior = store.settings.triggerBehavior
        switch behavior {
        case .toggle:
            return
        case .holdAndRelease:
            didConsumeHoldRelease = true
            if let idx = viewModel.selectedIndex {
                launchItem(at: idx)
            } else {
                dismiss(restorePreviousApp: true)
            }
        case .smart:
            guard let shownAt else { return }
            let elapsed = Date().timeIntervalSince(shownAt)
            if elapsed >= 0.22 {
                didConsumeHoldRelease = true
                if let idx = viewModel.selectedIndex {
                    launchItem(at: idx)
                } else {
                    dismiss(restorePreviousApp: true)
                }
            }
        }
    }

    func switchMode() {
        var next = viewModel.activeMode
        next.toggle()
        viewModel.activeMode = next
        viewModel.selectedIndex = nil
        if store.settings.rememberLastMode {
            store.settings.displayMode = next
        }
        viewModel.modeBannerText = "Mode: \(next.rawValue)"
        if store.settings.hapticFeedback {
            NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
        }
    }

    private func currentItems() -> [LaunchItem] {
        switch viewModel.activeMode {
        case .userDefined:
            return store.items
        case .runningApps:
            return runningMonitor.runningLaunchItems()
        }
    }

    private func launchItem(at index: Int) {
        let items = currentItems()
        guard items.indices.contains(index) else { return }
        let item = items[index]
        let prev = previousFrontmostApp
        dismiss(restorePreviousApp: false)
        AppLauncherService.shared.launch(item, settings: store.settings, previousFrontmostApp: prev)
    }

    private func handleKeyEvent(_ event: NSEvent) -> Bool {
        let items = currentItems()
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])

        // ⌘, opens Settings
        if modifiers == .command, event.keyCode == UInt16(kVK_ANSI_Comma) {
            dismiss(restorePreviousApp: false)
            onOpenSettingsRequested?()
            return true
        }

        switch Int(event.keyCode) {
        case kVK_Escape:
            dismiss(restorePreviousApp: true)
            return true

        case kVK_Return, kVK_ANSI_KeypadEnter, kVK_Space:
            if let idx = viewModel.selectedIndex, items.indices.contains(idx) {
                launchItem(at: idx)
            } else if !items.isEmpty {
                launchItem(at: 0)
            } else {
                dismiss(restorePreviousApp: true)
            }
            return true

        case kVK_LeftArrow:
            moveSelection(dx: -1, dy: 0, count: items.count)
            return true

        case kVK_RightArrow:
            moveSelection(dx: 1, dy: 0, count: items.count)
            return true

        case kVK_UpArrow:
            moveSelection(dx: 0, dy: -1, count: items.count)
            return true

        case kVK_DownArrow:
            moveSelection(dx: 0, dy: 1, count: items.count)
            return true

        case kVK_ANSI_LeftBracket, kVK_ANSI_RightBracket, kVK_Tab:
            switchMode()
            return true

        default:
            break
        }

        guard let chars = event.charactersIgnoringModifiers?.lowercased(),
              let first = chars.first,
              modifiers.subtracting(.shift).isEmpty else {
            return false
        }

        // Number keys 1..9 quick select/launch
        if let digit = Int(String(first)), (1...9).contains(digit) {
            let targetIndex = digit - 1
            if items.indices.contains(targetIndex) {
                viewModel.selectedIndex = targetIndex
                launchItem(at: targetIndex)
                return true
            }
        }

        // A-Z navigation
        if first.isLetter {
            if let match = WheelGeometry.nextMatchingIndex(
                for: first,
                in: items,
                currentIndex: viewModel.selectedIndex
            ) {
                viewModel.selectedIndex = match.index
                if store.settings.hapticFeedback {
                    NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                }
                if store.settings.letterKeyBehavior == .launchIfUnique && match.matchCount == 1 {
                    launchItem(at: match.index)
                }
                return true
            }
        }

        return false
    }

    private func moveSelection(dx: CGFloat, dy: CGFloat, count: Int) {
        guard count > 0 else { return }
        if let next = WheelGeometry.indexInDirection(
            dx: dx,
            dy: dy,
            count: count,
            currentIndex: viewModel.selectedIndex
        ) {
            viewModel.selectedIndex = next
            if store.settings.hapticFeedback {
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            }
        }
    }

    private func computeFrame(width: CGFloat, height: CGFloat) -> NSRect {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
            ?? NSScreen.main
            ?? NSScreen.screens[0]
        let visible = screen.visibleFrame

        var origin: CGPoint
        switch store.settings.wheelPosition {
        case .screenCenter:
            origin = CGPoint(
                x: visible.midX - width / 2.0,
                y: visible.midY - height / 2.0
            )
        case .mouseCursor:
            // Center of the wheel circle is slightly above vertical center because of the bottom label pill
            let wheelCenterYOffset = height - (width / 2.0) - 6
            origin = CGPoint(
                x: mouse.x - width / 2.0,
                y: mouse.y - wheelCenterYOffset
            )
        }

        // Clamp inside visible screen bounds
        origin.x = max(visible.minX + 8, min(origin.x, visible.maxX - width - 8))
        origin.y = max(visible.minY + 8, min(origin.y, visible.maxY - height - 8))

        return NSRect(x: origin.x, y: origin.y, width: width, height: height)
    }

    private func makeWheelView() -> WheelView {
        WheelView(
            viewModel: viewModel,
            store: store,
            runningMonitor: runningMonitor,
            onSelectAndLaunch: { [weak self] idx in
                self?.launchItem(at: idx)
            },
            onDismiss: { [weak self] in
                self?.dismiss(restorePreviousApp: true)
            },
            onSwitchMode: { [weak self] in
                self?.switchMode()
            },
            onOpenSettings: { [weak self] in
                self?.dismiss(restorePreviousApp: false)
                self?.onOpenSettingsRequested?()
            },
            onHideApp: { item in
                AppLauncherService.shared.hideApp(item)
            },
            onQuitApp: { item in
                AppLauncherService.shared.quitApp(item)
            },
            onRevealInFinder: { [weak self] item in
                self?.dismiss(restorePreviousApp: false)
                AppLauncherService.shared.revealInFinder(item)
            },
            onRemoveCustomItem: { [weak self] item in
                self?.store.removeItem(id: item.id)
                self?.viewModel.selectedIndex = nil
            }
        )
    }

    private func installOutsideClickMonitor() {
        removeOutsideClickMonitor()
        globalMouseObserver = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, let panel = self.panel, panel.isVisible else { return }
                let loc = NSEvent.mouseLocation
                if !panel.frame.contains(loc) {
                    self.dismiss(restorePreviousApp: false)
                }
            }
        }
    }

    private func removeOutsideClickMonitor() {
        if let globalMouseObserver {
            NSEvent.removeMonitor(globalMouseObserver)
            self.globalMouseObserver = nil
        }
    }
}

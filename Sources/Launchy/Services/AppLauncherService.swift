import AppKit

@MainActor
final class AppLauncherService {
    static let shared = AppLauncherService()

    private init() {}

    func launch(
        _ item: LaunchItem,
        settings: AppSettings,
        previousFrontmostApp: NSRunningApplication?
    ) {
        let shouldHideOthers = item.hideOtherAppsOnLaunch ?? settings.hideOtherAppsOnLaunch

        switch item.kind {
        case .application:
            let running = RunningAppsMonitor.shared.runningApplication(for: item)

            // Toggle behavior: if the target app was already frontmost, hide it
            if settings.toggleActiveAppToHide,
               let running,
               let prev = previousFrontmostApp,
               running.processIdentifier == prev.processIdentifier {
                running.hide()
                return
            }

            if let running, item.customArguments.isEmpty {
                running.unhide()
                running.activate(options: [.activateAllWindows])
                if shouldHideOthers {
                    hideOtherApplications(exceptPID: running.processIdentifier, exceptBundleID: item.bundleIdentifier)
                }
                return
            }

            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            config.hidesOthers = shouldHideOthers
            if !item.customArguments.isEmpty {
                config.arguments = item.customArguments
                config.createsNewApplicationInstance = true
            }

            NSWorkspace.shared.openApplication(at: item.url, configuration: config) { app, _ in
                if shouldHideOthers {
                    Task { @MainActor in
                        self.hideOtherApplications(
                            exceptPID: app?.processIdentifier,
                            exceptBundleID: item.bundleIdentifier
                        )
                    }
                }
            }

        case .folder, .file:
            NSWorkspace.shared.open(item.url)
            if shouldHideOthers {
                hideOtherApplications(exceptPID: nil, exceptBundleID: "com.apple.finder")
            }
        }
    }

    func hideApp(_ item: LaunchItem) {
        RunningAppsMonitor.shared.runningApplication(for: item)?.hide()
    }

    func quitApp(_ item: LaunchItem) {
        RunningAppsMonitor.shared.runningApplication(for: item)?.terminate()
    }

    func revealInFinder(_ item: LaunchItem) {
        NSWorkspace.shared.activateFileViewerSelecting([item.url])
    }

    private func hideOtherApplications(exceptPID: pid_t?, exceptBundleID: String?) {
        let selfPID = ProcessInfo.processInfo.processIdentifier
        for app in NSWorkspace.shared.runningApplications {
            guard app.activationPolicy == .regular,
                  app.processIdentifier != selfPID else { continue }
            if let exceptPID, app.processIdentifier == exceptPID { continue }
            if let exceptBundleID, app.bundleIdentifier == exceptBundleID { continue }
            app.hide()
        }
    }
}

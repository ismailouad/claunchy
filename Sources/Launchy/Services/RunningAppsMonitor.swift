import AppKit
import Combine

@MainActor
final class RunningAppsMonitor: ObservableObject {
    static let shared = RunningAppsMonitor()

    @Published private(set) var runningApps: [NSRunningApplication] = []
    @Published private(set) var runningBundleIDs: Set<String> = []
    @Published private(set) var runningPaths: Set<String> = []

    private var observers: [NSObjectProtocol] = []

    private init() {
        refresh()
        startObserving()
    }

    deinit {
        let nc = NSWorkspace.shared.notificationCenter
        for obs in observers {
            nc.removeObserver(obs)
        }
    }

    func refresh() {
        let selfPID = ProcessInfo.processInfo.processIdentifier
        let apps = NSWorkspace.shared.runningApplications.filter { app in
            app.processIdentifier != selfPID &&
            app.activationPolicy == .regular &&
            !app.isTerminated
        }

        // Put Finder last or keep stable alphabetical/launch order, active first?
        // Launchy keeps running apps cleanly ordered; sorting with active first or name-sorted is predictable.
        // Let's sort alphabetically with Finder always included cleanly so muscle memory stays consistent.
        let sorted = apps.sorted { lhs, rhs in
            let lName = lhs.localizedName ?? ""
            let rName = rhs.localizedName ?? ""
            return lName.localizedCaseInsensitiveCompare(rName) == .orderedAscending
        }

        self.runningApps = sorted
        self.runningBundleIDs = Set(sorted.compactMap(\.bundleIdentifier))
        self.runningPaths = Set(sorted.compactMap { $0.bundleURL?.standardizedFileURL.path })
    }

    func isRunning(_ item: LaunchItem) -> Bool {
        if let bundleID = item.bundleIdentifier, runningBundleIDs.contains(bundleID) {
            return true
        }
        return runningPaths.contains(item.url.standardizedFileURL.path)
    }

    func runningApplication(for item: LaunchItem) -> NSRunningApplication? {
        if let bundleID = item.bundleIdentifier,
           let match = runningApps.first(where: { $0.bundleIdentifier == bundleID }) {
            return match
        }
        let targetPath = item.url.standardizedFileURL.path
        return runningApps.first { $0.bundleURL?.standardizedFileURL.path == targetPath }
    }

    func runningLaunchItems() -> [LaunchItem] {
        runningApps.compactMap { app in
            guard let url = app.bundleURL else { return nil }
            let name = app.localizedName ?? url.deletingPathExtension().lastPathComponent
            return LaunchItem(
                id: UUID(uuidString: stableUUIDString(for: app.bundleIdentifier ?? url.path)) ?? UUID(),
                name: name,
                path: url.standardizedFileURL.path,
                bundleIdentifier: app.bundleIdentifier,
                kind: .application
            )
        }
    }

    private func startObserving() {
        let nc = NSWorkspace.shared.notificationCenter
        let names: [NSNotification.Name] = [
            NSWorkspace.didLaunchApplicationNotification,
            NSWorkspace.didTerminateApplicationNotification,
            NSWorkspace.didHideApplicationNotification,
            NSWorkspace.didUnhideApplicationNotification
        ]

        for name in names {
            let token = nc.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    self?.refresh()
                }
            }
            observers.append(token)
        }
    }

    private func stableUUIDString(for key: String) -> String {
        // Deterministic UUIDv4-like hex string from hash so SwiftUI view identity remains stable across refreshes
        var hash1: UInt64 = 14695981039346656037
        var hash2: UInt64 = 1099511628211
        for byte in key.utf8 {
            hash1 ^= UInt64(byte)
            hash1 &*= 1099511628211
            hash2 &+= UInt64(byte)
            hash2 &*= 6364136223846793005
        }
        let hex = String(format: "%016llx%016llx", hash1, hash2)
        let p1 = hex.prefix(8)
        let p2 = hex.dropFirst(8).prefix(4)
        let p3 = hex.dropFirst(12).prefix(4)
        let p4 = hex.dropFirst(16).prefix(4)
        let p5 = hex.dropFirst(20).prefix(12)
        return "\(p1)-\(p2)-\(p3)-\(p4)-\(p5)"
    }
}

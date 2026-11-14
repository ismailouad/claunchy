import Foundation
import Testing
@testable import Launchy

struct LaunchyTests {
    @Test
    func wheelGeometryPositionsForFourItems() {
        let center = CGPoint(x: 150, y: 150)
        let r: CGFloat = 100

        let p0 = WheelGeometry.itemPosition(index: 0, count: 4, radius: r, center: center)
        #expect(abs(p0.x - 150) < 0.001)
        #expect(abs(p0.y - 50) < 0.001) // 12 o'clock

        let p1 = WheelGeometry.itemPosition(index: 1, count: 4, radius: r, center: center)
        #expect(abs(p1.x - 250) < 0.001) // 3 o'clock
        #expect(abs(p1.y - 150) < 0.001)

        let p2 = WheelGeometry.itemPosition(index: 2, count: 4, radius: r, center: center)
        #expect(abs(p2.x - 150) < 0.001)
        #expect(abs(p2.y - 250) < 0.001) // 6 o'clock

        let p3 = WheelGeometry.itemPosition(index: 3, count: 4, radius: r, center: center)
        #expect(abs(p3.x - 50) < 0.001) // 9 o'clock
        #expect(abs(p3.y - 150) < 0.001)
    }

    @Test
    func wheelGeometryHitTestingAndDeadzone() {
        let center = CGPoint(x: 150, y: 150)
        let deadzone: CGFloat = 30

        #expect(WheelGeometry.index(at: CGPoint(x: 155, y: 145), center: center, count: 4, deadzoneRadius: deadzone) == nil)
        #expect(WheelGeometry.index(at: CGPoint(x: 150, y: 80), center: center, count: 4, deadzoneRadius: deadzone) == 0)
        #expect(WheelGeometry.index(at: CGPoint(x: 220, y: 150), center: center, count: 4, deadzoneRadius: deadzone) == 1)
        #expect(WheelGeometry.index(at: CGPoint(x: 150, y: 220), center: center, count: 4, deadzoneRadius: deadzone) == 2)
        #expect(WheelGeometry.index(at: CGPoint(x: 80, y: 150), center: center, count: 4, deadzoneRadius: deadzone) == 3)
    }

    @Test
    func letterNavigationCyclesThroughMatches() {
        let items = [
            LaunchItem(name: "Finder", path: "/System/Library/CoreServices/Finder.app"),
            LaunchItem(name: "Safari", path: "/Applications/Safari.app"),
            LaunchItem(name: "Slack", path: "/Applications/Slack.app"),
            LaunchItem(name: "System Settings", path: "/System/Applications/System Settings.app")
        ]

        let first = WheelGeometry.nextMatchingIndex(for: "s", in: items, currentIndex: nil)
        #expect(first?.index == 1)
        #expect(first?.matchCount == 3)

        let second = WheelGeometry.nextMatchingIndex(for: "s", in: items, currentIndex: 1)
        #expect(second?.index == 2)

        let third = WheelGeometry.nextMatchingIndex(for: "s", in: items, currentIndex: 2)
        #expect(third?.index == 3)

        let wrapped = WheelGeometry.nextMatchingIndex(for: "s", in: items, currentIndex: 3)
        #expect(wrapped?.index == 1)

        let unique = WheelGeometry.nextMatchingIndex(for: "f", in: items, currentIndex: nil)
        #expect(unique?.index == 0)
        #expect(unique?.matchCount == 1)
    }

    @Test
    @MainActor
    func settingsStorePersistenceAndBackup() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let configURL = tempDir.appendingPathComponent("config.json")
        let store = SettingsStore(configURL: configURL)
        store.settings.wheelSize = 340
        store.settings.wheelPosition = .mouseCursor

        let customItem = LaunchItem(name: "CustomFolder", path: tempDir.path, kind: .folder)
        store.items = [customItem]

        let reloaded = SettingsStore(configURL: configURL)
        #expect(reloaded.settings.wheelSize == 340)
        #expect(reloaded.settings.wheelPosition == .mouseCursor)
        #expect(reloaded.items == [customItem])

        let backupURL = tempDir.appendingPathComponent("backup.json")
        try store.exportBackup(to: backupURL)

        store.items = []
        try store.importBackup(from: backupURL)
        #expect(store.items == [customItem])
    }

    @Test
    func shortcutDefinitionDisplayAndModifiers() {
        let def = ShortcutDefinition(keyCode: 49, command: true, option: true, control: false, shift: false)
        #expect(def.displayString == "⌥⌘Space")
        #expect(def.hasModifier)
        #expect(def.carbonModifiers != 0)
    }

    @Test
    func iconLoaderDownsamplesToSingleCompactRepresentation() {
        let icon = IconLoader.shared.icon(for: "/System/Library/CoreServices/Finder.app", size: 64)
        #expect(icon.size.width == 64)
        #expect(icon.size.height == 64)
        #expect(icon.representations.count == 1)
        if let rep = icon.representations.first {
            #expect(rep.pixelsWide <= 128)
            #expect(rep.pixelsHigh <= 128)
        }
    }
}

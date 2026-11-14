import Foundation

enum DisplayMode: String, Codable, CaseIterable, Identifiable {
    case userDefined = "User-defined apps"
    case runningApps = "Running apps"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .userDefined: return "Custom"
        case .runningApps: return "Running"
        }
    }

    mutating func toggle() {
        self = (self == .userDefined) ? .runningApps : .userDefined
    }
}

enum WheelPosition: String, Codable, CaseIterable, Identifiable {
    case screenCenter = "Center of screen"
    case mouseCursor = "At mouse cursor"

    var id: String { rawValue }
}

enum WheelSizePreset: String, CaseIterable, Identifiable {
    case tiny = "Tiny"
    case small = "Small"
    case medium = "Medium"
    case large = "Large"

    var id: String { rawValue }

    var diameter: Double {
        switch self {
        case .tiny: return 210
        case .small: return 255
        case .medium: return 300
        case .large: return 365
        }
    }

    static func matching(diameter: Double) -> WheelSizePreset? {
        allCases.first { abs($0.diameter - diameter) < 2.0 }
    }
}

enum TriggerBehavior: String, Codable, CaseIterable, Identifiable {
    case smart = "Smart (Tap to toggle, Hold & release to launch)"
    case toggle = "Toggle (Press to open, Click/Enter to launch)"
    case holdAndRelease = "Hold & Release (Release modifier to launch)"

    var id: String { rawValue }
}

enum LetterKeyBehavior: String, Codable, CaseIterable, Identifiable {
    case selectAndCycle = "Select & cycle matches"
    case launchIfUnique = "Launch immediately if unique"

    var id: String { rawValue }
}

enum WheelTheme: String, Codable, CaseIterable, Identifiable {
    case system = "System"
    case dark = "Dark"
    case light = "Light"

    var id: String { rawValue }
}

struct AppSettings: Codable, Equatable {
    var displayMode: DisplayMode = .userDefined
    var rememberLastMode: Bool = false
    var wheelPosition: WheelPosition = .screenCenter
    var wheelSize: Double = 300
    var iconSize: Double = 44
    var deadzoneRadius: Double = 34
    var theme: WheelTheme = .system
    var showAppNames: Bool = true
    var showRunningIndicators: Bool = true
    var showShortcutBadges: Bool = false
    var hapticFeedback: Bool = true
    var hideOtherAppsOnLaunch: Bool = false
    var toggleActiveAppToHide: Bool = false
    var launchAtLogin: Bool = false
    var showInDock: Bool = false
    var showMenuBarIcon: Bool = true
    var shortcut: ShortcutDefinition = .defaultShortcut
    var triggerBehavior: TriggerBehavior = .smart
    var letterKeyBehavior: LetterKeyBehavior = .selectAndCycle
}

struct LaunchyConfigurationBackup: Codable {
    var version: Int = 1
    var settings: AppSettings
    var items: [LaunchItem]
}

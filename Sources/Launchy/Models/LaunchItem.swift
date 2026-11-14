import Foundation
import AppKit

enum LaunchItemKind: String, Codable, Equatable, CaseIterable {
    case application
    case folder
    case file

    var badgeSymbol: String {
        switch self {
        case .application: return "app.fill"
        case .folder: return "folder.fill"
        case .file: return "doc.fill"
        }
    }
}

struct LaunchItem: Identifiable, Codable, Equatable, Hashable {
    var id: UUID
    var name: String
    var path: String
    var bundleIdentifier: String?
    var kind: LaunchItemKind
    var customArguments: [String]
    var hideOtherAppsOnLaunch: Bool?
    var customKey: String?

    init(
        id: UUID = UUID(),
        name: String,
        path: String,
        bundleIdentifier: String? = nil,
        kind: LaunchItemKind = .application,
        customArguments: [String] = [],
        hideOtherAppsOnLaunch: Bool? = nil,
        customKey: String? = nil
    ) {
        self.id = id
        self.name = name
        self.path = path
        self.bundleIdentifier = bundleIdentifier
        self.kind = kind
        self.customArguments = customArguments
        self.hideOtherAppsOnLaunch = hideOtherAppsOnLaunch
        self.customKey = customKey
    }

    var url: URL {
        URL(fileURLWithPath: path)
    }

    var existsOnDisk: Bool {
        FileManager.default.fileExists(atPath: path)
    }

    var triggerCharacter: Character? {
        if let customKey, let first = customKey.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().first {
            return first
        }
        return name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().first
    }

    static func from(url: URL) -> LaunchItem? {
        let standardized = url.standardizedFileURL
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: standardized.path, isDirectory: &isDirectory) else {
            return nil
        }

        let isAppBundle = standardized.pathExtension.lowercased() == "app"
        let kind: LaunchItemKind
        var bundleID: String?

        if isAppBundle {
            kind = .application
            bundleID = Bundle(url: standardized)?.bundleIdentifier
        } else if isDirectory.boolValue {
            kind = .folder
        } else {
            kind = .file
        }

        let displayName = FileManager.default.displayName(atPath: standardized.path)
            .replacingOccurrences(of: ".app", with: "")

        return LaunchItem(
            name: displayName.isEmpty ? standardized.deletingPathExtension().lastPathComponent : displayName,
            path: standardized.path,
            bundleIdentifier: bundleID,
            kind: kind
        )
    }
}

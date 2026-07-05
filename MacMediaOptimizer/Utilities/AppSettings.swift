import Foundation

enum AppSettings {
    private static let compressionPresetKey = "compressionPreset"
    private static let saveModeKey = "saveMode"
    private static let lifetimeBytesSavedKey = "lifetimeBytesSaved"
    private static let hotFolderPathKey = "hotFolderPath"
    private static let hotFolderBookmarkKey = "hotFolderBookmark"
    private static let hotFolderEnabledKey = "hotFolderEnabled"
    private static let maximumCompressionVideoModeKey = "maximumCompressionVideoMode"
    private static let shelfRequireModifierEnabledKey = "shelfRequireModifierEnabled"
    private static let shelfModifierKeyStorageKey = "shelfModifierKey"
    private static let shelfScreenCornerKey = "shelfScreenCorner"
    private static let toolPathPrefix = "toolPath."

    static var compressionPreset: CompressionPreset {
        get {
            let raw = UserDefaults.standard.integer(forKey: compressionPresetKey)
            return CompressionPreset(rawValue: raw) ?? .visuallyLossless
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: compressionPresetKey)
        }
    }

    static var saveMode: SaveMode {
        get {
            guard let raw = UserDefaults.standard.string(forKey: saveModeKey),
                  let mode = SaveMode(rawValue: raw) else {
                return .copyWithSuffix
            }
            return mode
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: saveModeKey)
        }
    }

    static var lifetimeBytesSaved: Int64 {
        get { Int64(UserDefaults.standard.integer(forKey: lifetimeBytesSavedKey)) }
        set { UserDefaults.standard.set(Int(newValue), forKey: lifetimeBytesSavedKey) }
    }

    static var hotFolderEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: hotFolderEnabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: hotFolderEnabledKey) }
    }

    static var shelfRequireModifier: Bool {
        get {
            if UserDefaults.standard.object(forKey: shelfRequireModifierEnabledKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: shelfRequireModifierEnabledKey)
        }
        set { UserDefaults.standard.set(newValue, forKey: shelfRequireModifierEnabledKey) }
    }

    static var shelfModifierKey: ShelfModifierKey {
        get {
            guard let raw = UserDefaults.standard.string(forKey: shelfModifierKeyStorageKey),
                  let key = ShelfModifierKey(rawValue: raw) else {
                return .shift
            }
            return key
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: shelfModifierKeyStorageKey) }
    }

    static var shelfScreenCorner: ShelfScreenCorner {
        get {
            guard let raw = UserDefaults.standard.string(forKey: shelfScreenCornerKey),
                  let corner = ShelfScreenCorner(rawValue: raw) else {
                return .bottomRight
            }
            return corner
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: shelfScreenCornerKey) }
    }

    static var maximumCompressionVideoMode: Bool {
        get { UserDefaults.standard.bool(forKey: maximumCompressionVideoModeKey) }
        set { UserDefaults.standard.set(newValue, forKey: maximumCompressionVideoModeKey) }
    }

    static var hotFolderPath: String? {
        get { UserDefaults.standard.string(forKey: hotFolderPathKey) }
        set { UserDefaults.standard.set(newValue, forKey: hotFolderPathKey) }
    }

    static func setHotFolder(_ url: URL) {
        hotFolderPath = url.path
        if let bookmark = try? url.bookmarkData(
            options: .withSecurityScope,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        ) {
            UserDefaults.standard.set(bookmark, forKey: hotFolderBookmarkKey)
        }
    }

    static func resolveHotFolder() -> URL? {
        if let path = hotFolderPath {
            let url = URL(fileURLWithPath: path, isDirectory: true)
            if FileManager.default.fileExists(atPath: url.path) {
                _ = url.startAccessingSecurityScopedResource()
                return url
            }
        }
        guard let data = UserDefaults.standard.data(forKey: hotFolderBookmarkKey) else {
            return nil
        }
        var isStale = false
        guard let url = try? URL(
            resolvingBookmarkData: data,
            options: .withSecurityScope,
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        ) else {
            return nil
        }
        _ = url.startAccessingSecurityScopedResource()
        hotFolderPath = url.path
        return url
    }

    static func toolPath(for tool: ExternalTool) -> String {
        UserDefaults.standard.string(forKey: toolPathPrefix + tool.rawValue) ?? ""
    }

    static func setToolPath(_ path: String, for tool: ExternalTool) {
        UserDefaults.standard.set(path, forKey: toolPathPrefix + tool.rawValue)
    }

    static var toolPaths: [ExternalTool: String] {
        Dictionary(uniqueKeysWithValues: ExternalTool.allCases.map { ($0, toolPath(for: $0)) })
    }
}

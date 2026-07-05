import Foundation

enum AppSettings {
    private static let compressionPresetKey = "compressionPreset"
    private static let saveModeKey = "saveMode"
    private static let lifetimeBytesSavedKey = "lifetimeBytesSaved"
    private static let hotFolderPathKey = "hotFolderPath"
    private static let hotFolderBookmarkKey = "hotFolderBookmark"
    private static let hotFolderEnabledKey = "hotFolderEnabled"
    private static let watchFolderPathsKey = "watchFolderPaths"
    private static let watchFolderBookmarksKey = "watchFolderBookmarks"
    private static let maximumCompressionVideoModeKey = "maximumCompressionVideoMode"
    private static let shelfRequireModifierEnabledKey = "shelfRequireModifierEnabled"
    private static let shelfModifierKeyStorageKey = "shelfModifierKey"
    private static let shelfScreenCornerKey = "shelfScreenCorner"
    private static let shelfAutoDismissSecondsKey = "shelfAutoDismissSeconds"
    private static let launchAtLoginEnabledKey = "launchAtLoginEnabled"
    private static let toolPathPrefix = "toolPath."
    private static let processingPipelinesKey = "processingPipelines"
    private static let shelfLayoutPresetKey = "shelfLayoutPreset"
    private static let shelfProcessSlotsKey = "shelfProcessSlots"

    static var compressionPreset: CompressionPreset {
        get {
            let raw = UserDefaults.standard.integer(forKey: compressionPresetKey)
            return CompressionPreset(rawValue: raw) ?? .balanced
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
            if UserDefaults.standard.object(forKey: shelfRequireModifierEnabledKey) != nil,
               !UserDefaults.standard.bool(forKey: shelfRequireModifierEnabledKey) {
                return .none
            }
            guard let raw = UserDefaults.standard.string(forKey: shelfModifierKeyStorageKey),
                  let key = ShelfModifierKey(rawValue: raw) else {
                return .shift
            }
            return key
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: shelfModifierKeyStorageKey)
            UserDefaults.standard.set(newValue != .none, forKey: shelfRequireModifierEnabledKey)
        }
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

    static var shelfAutoDismissSeconds: Int {
        get {
            if UserDefaults.standard.object(forKey: shelfAutoDismissSecondsKey) == nil {
                return ShelfAutoDismissDuration.default.rawValue
            }
            let stored = UserDefaults.standard.integer(forKey: shelfAutoDismissSecondsKey)
            return ShelfAutoDismissDuration.normalized(seconds: stored).rawValue
        }
        set {
            UserDefaults.standard.set(
                ShelfAutoDismissDuration.normalized(seconds: newValue).rawValue,
                forKey: shelfAutoDismissSecondsKey
            )
        }
    }

    static var launchAtLoginEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: launchAtLoginEnabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: launchAtLoginEnabledKey) }
    }

    static var maximumCompressionVideoMode: Bool {
        get { UserDefaults.standard.bool(forKey: maximumCompressionVideoModeKey) }
        set { UserDefaults.standard.set(newValue, forKey: maximumCompressionVideoModeKey) }
    }

    static var hotFolderPath: String? {
        get { watchFolderPaths.first }
        set {
            if let newValue {
                watchFolderPaths = [newValue]
            } else {
                watchFolderPaths = []
            }
        }
    }

    static var watchFolderPaths: [String] {
        get {
            migrateLegacyHotFolderIfNeeded()
            return UserDefaults.standard.stringArray(forKey: watchFolderPathsKey) ?? []
        }
        set {
            UserDefaults.standard.set(newValue, forKey: watchFolderPathsKey)
        }
    }

    static var watchFolderBookmarks: [Data] {
        get {
            migrateLegacyHotFolderIfNeeded()
            return UserDefaults.standard.array(forKey: watchFolderBookmarksKey) as? [Data] ?? []
        }
        set {
            UserDefaults.standard.set(newValue, forKey: watchFolderBookmarksKey)
        }
    }

    static func addWatchFolder(_ url: URL) {
        migrateLegacyHotFolderIfNeeded()
        var paths = watchFolderPaths
        guard !paths.contains(url.path) else { return }
        paths.append(url.path)
        watchFolderPaths = paths

        if let bookmark = try? url.bookmarkData(
            options: .withSecurityScope,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        ) {
            var bookmarks = watchFolderBookmarks
            bookmarks.append(bookmark)
            watchFolderBookmarks = bookmarks
        }
    }

    static func removeWatchFolder(at path: String) {
        migrateLegacyHotFolderIfNeeded()
        var paths = watchFolderPaths
        guard let index = paths.firstIndex(of: path) else { return }
        paths.remove(at: index)
        watchFolderPaths = paths

        var bookmarks = watchFolderBookmarks
        if bookmarks.indices.contains(index) {
            bookmarks.remove(at: index)
            watchFolderBookmarks = bookmarks
        }
    }

    static func setHotFolder(_ url: URL) {
        addWatchFolder(url)
    }

    static func resolveWatchFolders() -> [URL] {
        migrateLegacyHotFolderIfNeeded()
        var resolved: [URL] = []
        let paths = watchFolderPaths
        let bookmarks = watchFolderBookmarks

        for (index, path) in paths.enumerated() {
            let url = URL(fileURLWithPath: path, isDirectory: true)
            if FileManager.default.fileExists(atPath: url.path) {
                _ = url.startAccessingSecurityScopedResource()
                resolved.append(url)
                continue
            }

            guard bookmarks.indices.contains(index) else { continue }
            var isStale = false
            guard let bookmarkURL = try? URL(
                resolvingBookmarkData: bookmarks[index],
                options: .withSecurityScope,
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            ) else {
                continue
            }
            _ = bookmarkURL.startAccessingSecurityScopedResource()
            resolved.append(bookmarkURL)
        }

        return resolved
    }

    static func resolveHotFolder() -> URL? {
        resolveWatchFolders().first
    }

    private static func migrateLegacyHotFolderIfNeeded() {
        guard UserDefaults.standard.object(forKey: watchFolderPathsKey) == nil else { return }

        var paths: [String] = []
        var bookmarks: [Data] = []

        if let legacyPath = UserDefaults.standard.string(forKey: hotFolderPathKey) {
            paths.append(legacyPath)
        }
        if let legacyBookmark = UserDefaults.standard.data(forKey: hotFolderBookmarkKey) {
            bookmarks.append(legacyBookmark)
        }

        if !paths.isEmpty {
            UserDefaults.standard.set(paths, forKey: watchFolderPathsKey)
            UserDefaults.standard.set(bookmarks, forKey: watchFolderBookmarksKey)
        }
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

    static var processingPipelines: [ProcessingPipeline] {
        get {
            guard let data = UserDefaults.standard.data(forKey: processingPipelinesKey),
                  let decoded = try? JSONDecoder().decode([ProcessingPipeline].self, from: data) else {
                return PipelineSettings.defaultPipelines()
            }
            return decoded.isEmpty ? PipelineSettings.defaultPipelines() : decoded
        }
        set {
            let data = try? JSONEncoder().encode(newValue)
            UserDefaults.standard.set(data, forKey: processingPipelinesKey)
            shelfProcessSlots = PipelineSettings.normalizeSlots(
                shelfProcessSlots,
                layout: shelfLayoutPreset,
                pipelines: newValue
            )
        }
    }

    static var shelfLayoutPreset: ShelfLayoutPreset {
        get {
            guard let raw = UserDefaults.standard.string(forKey: shelfLayoutPresetKey),
                  let preset = ShelfLayoutPreset(rawValue: raw) else {
                return PipelineSettings.defaultLayout()
            }
            return preset
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: shelfLayoutPresetKey)
            shelfProcessSlots = PipelineSettings.normalizeSlots(
                shelfProcessSlots,
                layout: newValue,
                pipelines: processingPipelines
            )
        }
    }

    static var shelfProcessSlots: [ShelfProcessSlot] {
        get {
            let layout = shelfLayoutPreset
            let pipelines = processingPipelines

            guard let data = UserDefaults.standard.data(forKey: shelfProcessSlotsKey),
                  let decoded = try? JSONDecoder().decode([ShelfProcessSlot].self, from: data) else {
                return PipelineSettings.defaultSlots(pipelines: pipelines, layout: layout)
            }

            return PipelineSettings.normalizeSlots(decoded, layout: layout, pipelines: pipelines)
        }
        set {
            let normalized = PipelineSettings.normalizeSlots(
                newValue,
                layout: shelfLayoutPreset,
                pipelines: processingPipelines
            )
            let data = try? JSONEncoder().encode(normalized)
            UserDefaults.standard.set(data, forKey: shelfProcessSlotsKey)
        }
    }

    static func pipeline(for id: UUID) -> ProcessingPipeline? {
        processingPipelines.first { $0.id == id }
    }

    static func resolvedPipeline(for assignment: ProcessAssignment) -> ProcessingPipeline? {
        guard case let .pipeline(id) = assignment else { return nil }
        guard let pipeline = pipeline(for: id), pipeline.isEnabled else { return nil }
        return pipeline
    }
}

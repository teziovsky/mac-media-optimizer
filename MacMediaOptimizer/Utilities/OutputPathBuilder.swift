import Foundation

enum SaveMode: String, CaseIterable, Identifiable, Codable {
    case copyWithSuffix
    case replaceInPlace

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .copyWithSuffix: return "Copy with “-optimized” suffix"
        case .replaceInPlace: return "Replace original in place"
        }
    }
}

enum OutputPathBuilder {
    static let optimizedSuffix = "-optimized"

    static func outputURL(for inputURL: URL, saveMode: SaveMode, outputExtension: String? = nil) -> URL {
        switch saveMode {
        case .copyWithSuffix:
            return optimizedSiblingURL(for: inputURL, outputExtension: outputExtension)
        case .replaceInPlace:
            let ext = outputExtension ?? inputURL.pathExtension
            let tempName = inputURL.deletingPathExtension().lastPathComponent + ".optimizing"
            let tempURL = inputURL.deletingLastPathComponent()
                .appendingPathComponent(tempName)
                .appendingPathExtension(ext)
            return tempURL
        }
    }

    static func optimizedSiblingURL(for inputURL: URL, outputExtension: String? = nil) -> URL {
        let base = inputURL.deletingPathExtension().lastPathComponent
        let ext = outputExtension ?? inputURL.pathExtension
        let directory = inputURL.deletingLastPathComponent()
        if ext.isEmpty {
            return directory.appendingPathComponent(base + optimizedSuffix)
        }
        return directory
            .appendingPathComponent(base + optimizedSuffix)
            .appendingPathExtension(ext)
    }

    /// Returns true for optimizer-generated outputs that should not be re-processed.
    static func isGeneratedOutput(for url: URL) -> Bool {
        let stem = url.deletingPathExtension().lastPathComponent
        if stem.hasSuffix(optimizedSuffix) {
            return true
        }
        if stem.hasSuffix(".optimizing") {
            return true
        }
        if url.pathExtension == "backup-original" {
            return true
        }
        return false
    }

    static func finalURL(afterWriting tempURL: URL, inputURL: URL, saveMode: SaveMode) -> URL {
        switch saveMode {
        case .copyWithSuffix:
            return tempURL
        case .replaceInPlace:
            return inputURL
        }
    }

    static func commitReplaceInPlace(tempURL: URL, inputURL: URL) throws {
        let backupURL = inputURL.deletingPathExtension().appendingPathExtension("backup-original")
        if FileManager.default.fileExists(atPath: backupURL.path) {
            try FileManager.default.removeItem(at: backupURL)
        }
        try FileManager.default.moveItem(at: inputURL, to: backupURL)
        do {
            try FileManager.default.moveItem(at: tempURL, to: inputURL)
            try? FileManager.default.removeItem(at: backupURL)
        } catch {
            if FileManager.default.fileExists(atPath: backupURL.path),
               !FileManager.default.fileExists(atPath: inputURL.path) {
                try? FileManager.default.moveItem(at: backupURL, to: inputURL)
            }
            throw error
        }
    }
}

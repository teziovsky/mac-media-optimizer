import Foundation

enum SupportedMediaCollector {
    private static var retainedSecurityScopedURLs: [URL] = []

    static func retainSecurityScopedAccess(for url: URL) {
        guard url.startAccessingSecurityScopedResource() else { return }
        guard !retainedSecurityScopedURLs.contains(where: { $0.path == url.path }) else { return }
        retainedSecurityScopedURLs.append(url)
    }

    static func supportedFiles(
        in directory: URL,
        fileManager: FileManager = .default
    ) -> [URL] {
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: directory.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            return []
        }

        guard let enumerator = fileManager.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey, .isDirectoryKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            return []
        }

        var urls: [URL] = []
        for case let url as URL in enumerator {
            if (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                continue
            }
            guard (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else {
                continue
            }
            guard MediaTypeDetector.isSupported(url) else { continue }
            guard !OutputPathBuilder.isGeneratedOutput(for: url) else { continue }
            urls.append(url)
        }

        return urls.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }

    static func expandedDropURLs(
        from urls: [URL],
        fileManager: FileManager = .default
    ) -> [URL] {
        var expanded: [URL] = []

        for url in urls {
            retainSecurityScopedAccess(for: url)

            var isDirectory: ObjCBool = false
            if fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory),
               isDirectory.boolValue {
                expanded.append(contentsOf: supportedFiles(in: url, fileManager: fileManager))
            } else if MediaTypeDetector.isSupported(url),
                      !OutputPathBuilder.isGeneratedOutput(for: url) {
                expanded.append(url)
            }
        }

        return expanded
    }
}

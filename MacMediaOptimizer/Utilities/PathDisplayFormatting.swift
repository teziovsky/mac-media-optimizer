import Foundation

enum PathDisplayFormatting {
    static func displayPath(for path: String, homeDirectory: String? = nil) -> String {
        let home = normalizedHomeDirectory(homeDirectory)
        guard !home.isEmpty else { return path }

        if path == home {
            return "~"
        }

        let prefix = home + "/"
        if path.hasPrefix(prefix) {
            return "~/" + String(path.dropFirst(prefix.count))
        }

        return path
    }

    private static func normalizedHomeDirectory(_ homeDirectory: String?) -> String {
        let home = homeDirectory ?? FileManager.default.homeDirectoryForCurrentUser.path
        if home.hasSuffix("/") {
            return String(home.dropLast())
        }
        return home
    }
}

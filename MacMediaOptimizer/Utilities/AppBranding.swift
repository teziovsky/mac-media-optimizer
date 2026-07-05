import Foundation

/// Single source of truth for user-facing branding strings.
enum AppBranding {
    static let fallbackAppName = "Mac Media Optimizer"

    static let appName: String =
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? fallbackAppName

    static let tagline = "Drop images, videos, PDFs, and GIFs to optimize offline."
    static let dropHint = "Drop files here to optimize"
    static let shelfHint = "Drop files on the shelf"
    static let menuBarIcon = "arrow.down.right.and.arrow.up.left.circle.fill"
}

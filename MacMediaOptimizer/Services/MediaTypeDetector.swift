import Foundation
import UniformTypeIdentifiers

enum MediaTypeDetector {
    private static let imageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "webp", "heic", "heif", "tif", "tiff"
    ]
    private static let videoExtensions: Set<String> = ["mp4", "mov", "m4v"]
    private static let pdfExtensions: Set<String> = ["pdf"]
    private static let gifExtensions: Set<String> = ["gif"]

    static func mediaKind(for url: URL) -> SupportedMediaKind {
        let ext = url.pathExtension.lowercased()
        if imageExtensions.contains(ext) { return .image }
        if videoExtensions.contains(ext) { return .video }
        if pdfExtensions.contains(ext) { return .pdf }
        if gifExtensions.contains(ext) { return .gif }
        return .unsupported
    }

    static func isSupported(_ url: URL) -> Bool {
        mediaKind(for: url) != .unsupported
    }

    static func fileSize(at url: URL) -> Int64 {
        (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
    }
}

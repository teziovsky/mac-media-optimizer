import Foundation
import UniformTypeIdentifiers

enum MediaTypeDetector {
    private static let videoExtensions: Set<String> = ["mp4", "mov", "m4v", "mkv"]
    private static let pdfExtensions: Set<String> = ["pdf"]
    private static let gifExtensions: Set<String> = ["gif"]

    static func mediaKind(for url: URL) -> SupportedMediaKind {
        let ext = url.pathExtension.lowercased()
        if pdfExtensions.contains(ext) { return .pdf }
        if gifExtensions.contains(ext) { return .gif }
        if videoExtensions.contains(ext) { return .video }
        if isImage(url) { return .image }
        return .unsupported
    }

    static func isSupported(_ url: URL) -> Bool {
        mediaKind(for: url) != .unsupported
    }

    static func fileSize(at url: URL) -> Int64 {
        (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
    }

    private static func isImage(_ url: URL) -> Bool {
        if let contentType = try? url.resourceValues(forKeys: [.contentTypeKey]).contentType,
            contentType.conforms(to: .image),
            !contentType.conforms(to: .gif)
        {
            return true
        }

        guard let type = UTType(filenameExtension: url.pathExtension) else {
            return false
        }
        return type.conforms(to: .image) && !type.conforms(to: .gif)
    }
}

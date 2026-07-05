import AVFoundation
import AppKit
import SwiftUI

@MainActor
final class ShelfPreviewImageCache {
    static let shared = ShelfPreviewImageCache()

    private let cache = NSCache<NSString, NSImage>()

    private init() {
        cache.countLimit = 24
    }

    func cachedImage(for url: URL, mediaKind: SupportedMediaKind) -> NSImage? {
        cache.object(forKey: cacheKey(url: url, mediaKind: mediaKind))
    }

    func loadImage(for url: URL, mediaKind: SupportedMediaKind) async -> NSImage? {
        let key = cacheKey(url: url, mediaKind: mediaKind)
        if let cached = cache.object(forKey: key) {
            return cached
        }

        let image = await Task.detached(priority: .utility) {
            Self.generatePreview(url: url, mediaKind: mediaKind)
        }.value

        if let image {
            cache.setObject(image, forKey: key)
        }
        return image
    }

    private func cacheKey(url: URL, mediaKind: SupportedMediaKind) -> NSString {
        "\(url.path)|\(mediaKind.rawValue)" as NSString
    }

    nonisolated private static func generatePreview(url: URL, mediaKind: SupportedMediaKind)
        -> NSImage?
    {
        switch mediaKind {
        case .image, .gif:
            return NSImage(contentsOf: url)
        case .video:
            return videoThumbnail(for: url)
        case .pdf, .unsupported:
            return NSWorkspace.shared.icon(forFile: url.path)
        }
    }

    nonisolated private static func videoThumbnail(for url: URL) -> NSImage? {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 640, height: 480)
        guard let cgImage = try? generator.copyCGImage(at: .zero, actualTime: nil) else {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return NSImage(cgImage: cgImage, size: .zero)
    }
}

struct ShelfPreviewBackground: View {
    let url: URL?
    let mediaKind: SupportedMediaKind
    let width: CGFloat
    let height: CGFloat

    @State private var image: NSImage?

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: width, height: height)
                    .clipped()
            } else {
                placeholder
            }
        }
        .task(id: taskID) {
            guard let url else {
                image = nil
                return
            }

            if let cached = ShelfPreviewImageCache.shared.cachedImage(
                for: url, mediaKind: mediaKind)
            {
                image = cached
                return
            }

            image = await ShelfPreviewImageCache.shared.loadImage(for: url, mediaKind: mediaKind)
        }
    }

    private var taskID: String {
        guard let url else { return "none" }
        return "\(url.path)|\(mediaKind.rawValue)"
    }

    private var placeholder: some View {
        LinearGradient(
            colors: [Color(white: 0.18), Color(white: 0.10)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

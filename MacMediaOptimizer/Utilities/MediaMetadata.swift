import AVFoundation
import Foundation
import ImageIO
import PDFKit

enum MediaMetadata {
    static func dimensions(for url: URL, mediaKind: SupportedMediaKind) -> MediaDimensions? {
        switch mediaKind {
        case .image, .gif:
            return imageDimensions(at: url)
        case .video:
            return videoDimensions(at: url)
        case .pdf:
            return pdfDimensions(at: url)
        case .unsupported:
            return nil
        }
    }

    private static func imageDimensions(at url: URL) -> MediaDimensions? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0 else {
            return nil
        }
        return MediaDimensions(width: width, height: height)
    }

    private static func videoDimensions(at url: URL) -> MediaDimensions? {
        let asset = AVURLAsset(url: url)
        guard let track = asset.tracks(withMediaType: .video).first else { return nil }
        let size = track.naturalSize.applying(track.preferredTransform)
        let width = Int(abs(size.width).rounded())
        let height = Int(abs(size.height).rounded())
        guard width > 0, height > 0 else { return nil }
        return MediaDimensions(width: width, height: height)
    }

    private static func pdfDimensions(at url: URL) -> MediaDimensions? {
        guard let document = PDFDocument(url: url),
              let page = document.page(at: 0) else {
            return nil
        }
        let bounds = page.bounds(for: .mediaBox)
        let width = Int(bounds.width.rounded())
        let height = Int(bounds.height.rounded())
        guard width > 0, height > 0 else { return nil }
        return MediaDimensions(width: width, height: height)
    }
}

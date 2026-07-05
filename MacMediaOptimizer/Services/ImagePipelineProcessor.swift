import AppKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum ImagePipelineProcessorError: LocalizedError {
    case cannotReadImage
    case cannotWriteImage
    case unsupportedMediaKind
    case emptyPipeline

    var errorDescription: String? {
        switch self {
        case .cannotReadImage:
            return "Could not read the image file."
        case .cannotWriteImage:
            return "Could not write the processed image."
        case .unsupportedMediaKind:
            return "This pipeline only supports image files."
        case .emptyPipeline:
            return "The pipeline has no steps to run."
        }
    }
}

struct ImagePipelineResult: Sendable {
    let processedURL: URL
    let outputExtension: String
    let didTransform: Bool
    let cleanupURLs: [URL]
}

enum ImagePipelineProcessor {
    static func process(
        inputURL: URL,
        pipeline: ProcessingPipeline,
        preset: CompressionPreset
    ) throws -> ImagePipelineResult {
        guard pipeline.mediaKind == .image else {
            throw ImagePipelineProcessorError.unsupportedMediaKind
        }
        guard !pipeline.steps.isEmpty else {
            throw ImagePipelineProcessorError.emptyPipeline
        }

        guard let source = CGImageSourceCreateWithURL(inputURL as CFURL, nil),
              CGImageSourceGetCount(source) > 0 else {
            throw ImagePipelineProcessorError.cannotReadImage
        }

        var outputFormat: ImageOutputFormat?
        var maxDimension: Int?

        for step in pipeline.steps {
            switch step {
            case let .convertImageFormat(format):
                outputFormat = format
            case let .resizeImageMaxDimension(dimension):
                maxDimension = PipelineSettings.clampedMaxDimension(dimension)
            }
        }

        let originalExtension = inputURL.pathExtension.lowercased()
        let targetExtension = outputFormat?.fileExtension ?? originalExtension
        let targetUTType = utType(for: targetExtension) ?? .jpeg

        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
        let pixelWidth = properties[kCGImagePropertyPixelWidth] as? Int ?? 0
        let pixelHeight = properties[kCGImagePropertyPixelHeight] as? Int ?? 0

        let needsResize: Bool = {
            guard let maxDimension, pixelWidth > 0, pixelHeight > 0 else { return false }
            return max(pixelWidth, pixelHeight) > maxDimension
        }()

        let needsFormatChange: Bool = {
            guard let outputFormat else { return false }
            return originalExtension != outputFormat.fileExtension
        }()

        if !needsResize && !needsFormatChange {
            return ImagePipelineResult(
                processedURL: inputURL,
                outputExtension: originalExtension.isEmpty ? targetExtension : originalExtension,
                didTransform: false,
                cleanupURLs: []
            )
        }

        guard var image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw ImagePipelineProcessorError.cannotReadImage
        }

        if needsResize, let maxDimension {
            image = try resize(image: image, maxDimension: maxDimension)
        }

        let tempURL = try makeTemporaryOutputURL(
            for: inputURL,
            extension: targetExtension
        )

        try write(
            image: image,
            to: tempURL,
            type: targetUTType,
            preset: preset,
            sourceProperties: properties
        )

        return ImagePipelineResult(
            processedURL: tempURL,
            outputExtension: targetExtension,
            didTransform: true,
            cleanupURLs: [tempURL]
        )
    }

    static func pixelDimensions(at url: URL) -> (width: Int, height: Int)? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              CGImageSourceGetCount(source) > 0 else {
            return nil
        }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
        guard let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int else {
            return nil
        }
        return (width, height)
    }

    static func resize(image: CGImage, maxDimension: Int) throws -> CGImage {
        let width = image.width
        let height = image.height
        guard width > 0, height > 0 else { return image }

        let largestSide = max(width, height)
        guard largestSide > maxDimension else { return image }

        let scale = Double(maxDimension) / Double(largestSide)
        let targetWidth = max(1, Int((Double(width) * scale).rounded()))
        let targetHeight = max(1, Int((Double(height) * scale).rounded()))

        let colorSpace = image.colorSpace ?? CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil,
            width: targetWidth,
            height: targetHeight,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw ImagePipelineProcessorError.cannotWriteImage
        }

        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: targetWidth, height: targetHeight))

        guard let resized = context.makeImage() else {
            throw ImagePipelineProcessorError.cannotWriteImage
        }

        return resized
    }

    private static func makeTemporaryOutputURL(for inputURL: URL, extension ext: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("MacMediaOptimizerPipeline", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let filename = inputURL.deletingPathExtension().lastPathComponent + "-pipeline-" + UUID().uuidString
        return directory
            .appendingPathComponent(filename)
            .appendingPathExtension(ext)
    }

    private static func write(
        image: CGImage,
        to outputURL: URL,
        type: UTType,
        preset: CompressionPreset,
        sourceProperties: [CFString: Any]
    ) throws {
        if FileManager.default.fileExists(atPath: outputURL.path) {
            try FileManager.default.removeItem(at: outputURL)
        }

        guard let destination = CGImageDestinationCreateWithURL(
            outputURL as CFURL,
            type.identifier as CFString,
            1,
            nil
        ) else {
            throw ImagePipelineProcessorError.cannotWriteImage
        }

        var properties = sourceProperties
        properties.removeValue(forKey: kCGImagePropertyPixelWidth)
        properties.removeValue(forKey: kCGImagePropertyPixelHeight)
        properties.removeValue(forKey: kCGImagePropertyOrientation)

        if type == .jpeg {
            properties[kCGImageDestinationLossyCompressionQuality] = Double(preset.jpegQuality) / 100.0
        }

        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw ImagePipelineProcessorError.cannotWriteImage
        }
    }

    private static func utType(for ext: String) -> UTType? {
        switch ext.lowercased() {
        case "jpg", "jpeg": return .jpeg
        case "png": return .png
        case "webp": return .webP
        case "heic", "heif": return .heic
        case "tif", "tiff": return .tiff
        default:
            return UTType(filenameExtension: ext)
        }
    }
}

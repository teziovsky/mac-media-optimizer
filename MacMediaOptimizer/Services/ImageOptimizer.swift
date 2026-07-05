import AppKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum ImageOptimizerError: LocalizedError {
    case cannotReadImage
    case cannotWriteImage

    var errorDescription: String? {
        switch self {
        case .cannotReadImage: return "Could not read the image file."
        case .cannotWriteImage: return "Could not write the optimized image."
        }
    }
}

enum ImageOptimizer {
    static func optimize(
        inputURL: URL,
        outputURL: URL,
        preset: CompressionPreset,
        vipsURL: URL?
    ) async throws {
        let parent = outputURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: outputURL.path) {
            try FileManager.default.removeItem(at: outputURL)
        }

        if let vipsURL {
            do {
                try await optimizeWithVips(
                    vipsURL: vipsURL,
                    inputURL: inputURL,
                    outputURL: outputURL,
                    preset: preset
                )
            } catch {
                if case CLIProcessError.cancelled = error {
                    throw error
                }
                try optimizeWithImageIO(inputURL: inputURL, outputURL: outputURL, preset: preset)
            }
        } else {
            try optimizeWithImageIO(inputURL: inputURL, outputURL: outputURL, preset: preset)
        }
    }

    static func vipsLoadPath(for inputURL: URL) -> String {
        let ext = inputURL.pathExtension.lowercased()
        if ext == "heic" || ext == "heif" {
            return inputURL.path + "[unlimited]"
        }
        return inputURL.path
    }

    private static func optimizeWithVips(
        vipsURL: URL,
        inputURL: URL,
        outputURL: URL,
        preset: CompressionPreset
    ) async throws {
        let ext = inputURL.pathExtension.lowercased()
        let options: String
        switch ext {
        case "png":
            options = preset.vipsPNGOptionsString()
        case "jpg", "jpeg":
            options = preset.vipsJPEGOptionsString()
        case "webp":
            options = "Q=\(preset.webpQuality)"
        default:
            options = "Q=\(preset.jpegQuality),strip"
        }

        let target = outputURL.path + "[\(options)]"
        _ = try await CLIProcessRunner.run(
            executable: vipsURL,
            arguments: ["copy", vipsLoadPath(for: inputURL), target],
            label: inputURL.lastPathComponent
        )
    }

    private static func optimizeWithImageIO(
        inputURL: URL,
        outputURL: URL,
        preset: CompressionPreset
    ) throws {
        guard let source = CGImageSourceCreateWithURL(inputURL as CFURL, nil),
            CGImageSourceGetCount(source) > 0
        else {
            throw ImageOptimizerError.cannotReadImage
        }

        let ext = inputURL.pathExtension.lowercased()
        let type = outputUTType(for: ext) ?? .jpeg
        guard
            let destination = CGImageDestinationCreateWithURL(
                outputURL as CFURL,
                type.identifier as CFString,
                1,
                nil
            )
        else {
            throw ImageOptimizerError.cannotWriteImage
        }

        var properties =
            (CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]) ?? [:]
        switch type {
        case .jpeg:
            properties[kCGImageDestinationLossyCompressionQuality] =
                Double(preset.jpegQuality) / 100.0
        case .png:
            properties[kCGImageDestinationLossyCompressionQuality] =
                preset.pngPaletteColors == nil ? 1.0 : 0.9
        default:
            break
        }

        CGImageDestinationAddImageFromSource(destination, source, 0, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw ImageOptimizerError.cannotWriteImage
        }
    }

    private static func outputUTType(for ext: String) -> UTType? {
        switch ext {
        case "png": return .png
        case "jpg", "jpeg": return .jpeg
        case "webp": return .webP
        case "heic", "heif": return .heic
        case "tif", "tiff": return .tiff
        default:
            guard let type = UTType(filenameExtension: ext),
                type.conforms(to: .image),
                supportedDestinationTypes.contains(type.identifier as CFString)
            else {
                return nil
            }
            return type
        }
    }

    private static var supportedDestinationTypes: [CFString] {
        CGImageDestinationCopyTypeIdentifiers() as? [CFString] ?? []
    }
}

import Foundation

enum CompressionPreset: Int, CaseIterable, Identifiable, Codable, Sendable {
    case visuallyLossless = 0
    case balanced = 1
    case smallest = 2

    var id: Int { rawValue }

    var displayName: String {
        switch self {
        case .visuallyLossless: return "Visually lossless"
        case .balanced: return "Balanced"
        case .smallest: return "Smallest"
        }
    }

    var detail: String {
        switch self {
        case .visuallyLossless:
            return "Imperceptible quality loss with the smallest practical file size."
        case .balanced:
            return "Moderate compression with good quality for sharing."
        case .smallest:
            return "Maximum size reduction; some quality loss may be visible."
        }
    }

    // MARK: - Image (libvips / ImageIO)

    var jpegQuality: Int {
        switch self {
        case .visuallyLossless: return 94
        case .balanced: return 85
        case .smallest: return 75
        }
    }

    var webpQuality: Int {
        switch self {
        case .visuallyLossless: return 92
        case .balanced: return 80
        case .smallest: return 68
        }
    }

    /// When nil, PNG is optimized losslessly. Otherwise palette reduction is applied.
    var pngPaletteColors: Int? {
        switch self {
        case .visuallyLossless: return nil
        case .balanced: return 256
        case .smallest: return 128
        }
    }

    // MARK: - Video

    var useMaximumCompressionVideoMode: Bool {
        self == .smallest
    }

    var hevcQuality: Float {
        switch self {
        case .visuallyLossless: return 0.75
        case .balanced: return 0.55
        case .smallest: return 0.40
        }
    }

    var ffmpegCRF: Int {
        switch self {
        case .visuallyLossless: return 22
        case .balanced: return 26
        case .smallest: return 32
        }
    }

    // MARK: - PDF (ghostscript DPI)

    var pdfColorImageResolution: Int {
        switch self {
        case .visuallyLossless: return 300
        case .balanced: return 200
        case .smallest: return 150
        }
    }

    var pdfUseQPDFLinearize: Bool {
        self == .visuallyLossless
    }

    // MARK: - GIF (gifsicle)

    var gifLossyLevel: Int {
        switch self {
        case .visuallyLossless: return 0
        case .balanced: return 30
        case .smallest: return 80
        }
    }

    // MARK: - CLI argument helpers (testable)

    func vipsJPEGOptionsString() -> String {
        "Q=\(jpegQuality),optimize_coding,trellis_quant,overshoot_deringing,interlace,optimize_scans,quant_table=3"
    }

    func vipsPNGOptionsString() -> String {
        if let colors = pngPaletteColors {
            return "compression=9,palette,palette-bit-depth=8,bitdepth=8,colors=\(colors)"
        }
        return "compression=9"
    }

    func gifsicleArguments() -> [String] {
        var args = ["-O3"]
        if gifLossyLevel > 0 {
            args.append("--lossy=\(gifLossyLevel)")
        }
        return args
    }

    func ghostscriptArguments(inputPath: String, outputPath: String) -> [String] {
        [
            "-sDEVICE=pdfwrite",
            "-dCompatibilityLevel=1.4",
            "-dNOPAUSE",
            "-dQUIET",
            "-dBATCH",
            "-dDetectDuplicateImages=true",
            "-dRemoveUnusedResources=true",
            "-dCompressFonts=true",
            "-dSubsetFonts=true",
            "-dColorImageResolution=\(pdfColorImageResolution)",
            "-dGrayImageResolution=\(pdfColorImageResolution)",
            "-dMonoImageResolution=\(pdfColorImageResolution)",
            "-sOutputFile=\(outputPath)",
            inputPath
        ]
    }
}

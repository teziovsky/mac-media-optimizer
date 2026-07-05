import Foundation
import PDFKit

enum PDFOptimizerError: LocalizedError {
    case ghostscriptMissing
    case optimizationFailed(String)

    var errorDescription: String? {
        switch self {
        case .ghostscriptMissing:
            return "Ghostscript is required for PDF optimization. Install it from Settings → Dependencies."
        case let .optimizationFailed(message):
            return message
        }
    }
}

enum PDFOptimizer {
    static func optimize(
        inputURL: URL,
        outputURL: URL,
        preset: CompressionPreset,
        ghostscriptURL: URL?,
        qpdfURL: URL?
    ) async throws {
        guard let ghostscriptURL else {
            throw PDFOptimizerError.ghostscriptMissing
        }

        let parent = outputURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: outputURL.path) {
            try FileManager.default.removeItem(at: outputURL)
        }

        var workingInput = inputURL
        var tempLinearized: URL?

        if preset.pdfUseQPDFLinearize, let qpdfURL {
            let temp = parent.appendingPathComponent(".linearized-\(UUID().uuidString).pdf")
            _ = try await CLIProcessRunner.run(
                executable: qpdfURL,
                arguments: ["--linearize", inputURL.path, temp.path],
                label: inputURL.lastPathComponent
            )
            workingInput = temp
            tempLinearized = temp
        }

        defer {
            if let tempLinearized {
                try? FileManager.default.removeItem(at: tempLinearized)
            }
        }

        _ = try await CLIProcessRunner.run(
            executable: ghostscriptURL,
            arguments: preset.ghostscriptArguments(inputPath: workingInput.path, outputPath: outputURL.path),
            label: inputURL.lastPathComponent
        )

        try preservePDFMetadata(from: inputURL, to: outputURL)
    }

    private static func preservePDFMetadata(from inputURL: URL, to outputURL: URL) throws {
        guard let sourceDocument = PDFDocument(url: inputURL),
              let outputDocument = PDFDocument(url: outputURL) else {
            return
        }

        if let attributes = sourceDocument.documentAttributes {
            outputDocument.documentAttributes = attributes
        }

        guard outputDocument.write(to: outputURL) else {
            throw PDFOptimizerError.optimizationFailed("Could not preserve PDF metadata.")
        }
    }
}

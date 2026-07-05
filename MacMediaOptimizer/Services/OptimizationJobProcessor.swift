import Foundation

@MainActor
enum OptimizationJobProcessor {
    static func runOptimizer(
        inputURL: URL,
        outputURL: URL,
        mediaKind: SupportedMediaKind,
        preset: CompressionPreset
    ) async throws {
        let paths = AppSettings.toolPaths
        switch mediaKind {
        case .image:
            try await ImageOptimizer.optimize(
                inputURL: inputURL,
                outputURL: outputURL,
                preset: preset,
                vipsURL: ToolDependencyManager.resolve(tool: .vips, configuredPath: paths[.vips] ?? "")
            )
        case .video:
            try await VideoOptimizer.optimize(
                inputURL: inputURL,
                outputURL: outputURL,
                preset: preset,
                ffmpegURL: ToolDependencyManager.resolve(tool: .ffmpeg, configuredPath: paths[.ffmpeg] ?? ""),
                maximumCompressionMode: AppSettings.maximumCompressionVideoMode && preset.useMaximumCompressionVideoMode
            )
        case .pdf:
            try await PDFOptimizer.optimize(
                inputURL: inputURL,
                outputURL: outputURL,
                preset: preset,
                ghostscriptURL: ToolDependencyManager.resolve(
                    tool: .ghostscript,
                    configuredPath: paths[.ghostscript] ?? ""
                ),
                qpdfURL: ToolDependencyManager.resolve(tool: .qpdf, configuredPath: paths[.qpdf] ?? "")
            )
        case .gif:
            try await GIFOptimizer.optimize(
                inputURL: inputURL,
                outputURL: outputURL,
                preset: preset,
                gifsicleURL: ToolDependencyManager.resolve(tool: .gifsicle, configuredPath: paths[.gifsicle] ?? "")
            )
        case .unsupported:
            throw OptimizationCoordinatorError.unsupportedFile
        }
    }

    static func validatePipelineAssignment(
        mediaKind: SupportedMediaKind,
        processAssignment: ProcessAssignment,
        processLabel: String
    ) -> String? {
        if case .pipeline = processAssignment {
            if mediaKind != .image {
                return "\(processLabel) only supports image files."
            }
            if AppSettings.resolvedPipeline(for: processAssignment) == nil {
                return "Pipeline is unavailable or disabled."
            }
        }
        return nil
    }

    static func missingDependencyMessage(for mediaKind: SupportedMediaKind) -> String? {
        let missing = ToolDependencyManager.missingRequiredTools(
            for: mediaKind,
            configuredPaths: AppSettings.toolPaths
        )
        guard !missing.isEmpty else { return nil }
        return "Missing: \(missing.map(\.displayName).joined(separator: ", "))"
    }

    static func isCancellation(_ error: Error, jobID: UUID, cancelledRunningJobID: UUID?) -> Bool {
        if cancelledRunningJobID == jobID { return true }
        if let cliError = error as? CLIProcessError, case .cancelled = cliError { return true }
        if let videoError = error as? VideoOptimizerError, case .exportCancelled = videoError { return true }
        return false
    }
}

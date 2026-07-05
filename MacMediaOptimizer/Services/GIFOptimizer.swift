import Foundation

enum GIFOptimizerError: LocalizedError {
    case gifsicleMissing
    case optimizationFailed(String)

    var errorDescription: String? {
        switch self {
        case .gifsicleMissing:
            return "Gifsicle is required for GIF optimization. Install it from Settings → Dependencies."
        case let .optimizationFailed(message):
            return message
        }
    }
}

enum GIFOptimizer {
    static func optimize(
        inputURL: URL,
        outputURL: URL,
        preset: CompressionPreset,
        gifsicleURL: URL?
    ) async throws {
        guard let gifsicleURL else {
            throw GIFOptimizerError.gifsicleMissing
        }

        let parent = outputURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: outputURL.path) {
            try FileManager.default.removeItem(at: outputURL)
        }

        var arguments = preset.gifsicleArguments()
        arguments += [inputURL.path, "-o", outputURL.path]

        _ = try await CLIProcessRunner.run(
            executable: gifsicleURL,
            arguments: arguments,
            label: inputURL.lastPathComponent
        )
    }
}

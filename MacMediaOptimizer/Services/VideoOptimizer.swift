import AVFoundation
import Foundation

enum VideoOptimizerError: LocalizedError {
    case exportFailed(String)
    case exportCancelled

    var errorDescription: String? {
        switch self {
        case .exportFailed(let message): return message
        case .exportCancelled: return "Video export was cancelled."
        }
    }
}

enum VideoOptimizer {
    private final class ActiveExportRegistry: @unchecked Sendable {
        static let shared = ActiveExportRegistry()
        private let lock = NSLock()
        private var exportSession: AVAssetExportSession?

        func register(_ session: AVAssetExportSession) {
            lock.lock()
            defer { lock.unlock() }
            exportSession = session
        }

        func unregister(_ session: AVAssetExportSession) {
            lock.lock()
            defer { lock.unlock() }
            if exportSession === session {
                exportSession = nil
            }
        }

        func cancelActive() {
            lock.lock()
            let session = exportSession
            exportSession = nil
            lock.unlock()

            session?.cancelExport()
        }
    }

    static func cancelActiveExport() {
        ActiveExportRegistry.shared.cancelActive()
    }

    static func optimize(
        inputURL: URL,
        outputURL: URL,
        preset: CompressionPreset,
        ffmpegURL: URL?,
        maximumCompressionMode: Bool
    ) async throws {
        let parent = outputURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: outputURL.path) {
            try FileManager.default.removeItem(at: outputURL)
        }

        if maximumCompressionMode, let ffmpegURL {
            try await optimizeWithFFmpeg(
                ffmpegURL: ffmpegURL,
                inputURL: inputURL,
                outputURL: outputURL,
                preset: preset,
                useAV1: true
            )
        } else {
            do {
                try await optimizeWithAVFoundation(
                    inputURL: inputURL,
                    outputURL: outputURL,
                    preset: preset
                )
            } catch {
                if case VideoOptimizerError.exportCancelled = error {
                    throw error
                }
                if let ffmpegURL {
                    try await optimizeWithFFmpeg(
                        ffmpegURL: ffmpegURL,
                        inputURL: inputURL,
                        outputURL: outputURL,
                        preset: preset,
                        useAV1: false
                    )
                } else {
                    throw error
                }
            }
        }
    }

    private static func optimizeWithAVFoundation(
        inputURL: URL,
        outputURL: URL,
        preset: CompressionPreset
    ) async throws {
        let asset = AVURLAsset(url: inputURL)
        guard
            let exportSession = AVAssetExportSession(
                asset: asset,
                presetName: AVAssetExportPresetHEVCHighestQuality
            )
        else {
            throw VideoOptimizerError.exportFailed("Could not create export session.")
        }

        exportSession.outputURL = outputURL
        exportSession.outputFileType = outputFileType(for: outputURL)
        exportSession.shouldOptimizeForNetworkUse = true
        exportSession.metadata = try await asset.load(.metadata)

        ActiveExportRegistry.shared.register(exportSession)

        if #available(macOS 15.0, *) {
            // Quality hint via export preset selection; finer control uses ffmpeg fallback.
            _ = preset.hevcQuality
        }

        try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<Void, Error>) in
            exportSession.exportAsynchronously {
                ActiveExportRegistry.shared.unregister(exportSession)
                switch exportSession.status {
                case .completed:
                    continuation.resume()
                case .cancelled:
                    continuation.resume(throwing: VideoOptimizerError.exportCancelled)
                case .failed:
                    let message =
                        exportSession.error?.localizedDescription ?? "Unknown export error"
                    continuation.resume(throwing: VideoOptimizerError.exportFailed(message))
                default:
                    continuation.resume(
                        throwing: VideoOptimizerError.exportFailed("Unexpected export status."))
                }
            }
        }
    }

    private static func optimizeWithFFmpeg(
        ffmpegURL: URL,
        inputURL: URL,
        outputURL: URL,
        preset: CompressionPreset,
        useAV1: Bool
    ) async throws {
        var arguments = [
            "-y", "-i", inputURL.path, "-map_metadata", "0", "-c:a", "aac", "-b:a", "128k",
        ]
        if useAV1 {
            arguments += ["-c:v", "libsvtav1", "-crf", String(preset.ffmpegCRF), "-preset", "6"]
        } else {
            arguments += [
                "-c:v", "hevc_videotoolbox",
                "-q:v", String(max(1, min(100, Int(preset.hevcQuality * 100)))),
            ]
        }
        arguments.append(outputURL.path)

        _ = try await CLIProcessRunner.run(
            executable: ffmpegURL,
            arguments: arguments,
            label: inputURL.lastPathComponent
        )
    }

    private static func outputFileType(for url: URL) -> AVFileType {
        switch url.pathExtension.lowercased() {
        case "mov": return .mov
        default: return .mp4
        }
    }
}

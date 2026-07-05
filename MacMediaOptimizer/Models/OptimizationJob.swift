import Foundation

enum SupportedMediaKind: String, Codable, Sendable {
    case image
    case video
    case pdf
    case gif
    case unsupported
}

enum OptimizationJobStatus: String, Codable, Sendable {
    case pending
    case running
    case completed
    case skipped
    case failed
}

struct OptimizationJob: Identifiable, Equatable, Sendable {
    let id: UUID
    let inputURL: URL
    let mediaKind: SupportedMediaKind
    var status: OptimizationJobStatus
    var originalBytes: Int64
    var outputBytes: Int64?
    var outputURL: URL?
    var message: String?
    var expiresAt: Date?
    var pausedExpiryRemaining: TimeInterval?

    init(
        id: UUID = UUID(),
        inputURL: URL,
        mediaKind: SupportedMediaKind,
        status: OptimizationJobStatus = .pending,
        originalBytes: Int64 = 0,
        outputBytes: Int64? = nil,
        outputURL: URL? = nil,
        message: String? = nil,
        expiresAt: Date? = nil,
        pausedExpiryRemaining: TimeInterval? = nil
    ) {
        self.id = id
        self.inputURL = inputURL
        self.mediaKind = mediaKind
        self.status = status
        self.originalBytes = originalBytes
        self.outputBytes = outputBytes
        self.outputURL = outputURL
        self.message = message
        self.expiresAt = expiresAt
        self.pausedExpiryRemaining = pausedExpiryRemaining
    }

    var bytesSaved: Int64 {
        guard let outputBytes, status == .completed || status == .skipped else { return 0 }
        return max(0, originalBytes - outputBytes)
    }

    var filename: String {
        inputURL.lastPathComponent
    }
}

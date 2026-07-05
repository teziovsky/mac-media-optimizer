import Foundation

enum OptimizationOutcome: String, Codable, Sendable {
    case completed
    case skipped
}

struct OptimizationRecord: Codable, Identifiable, Equatable, Sendable {
    let id: UUID
    let timestamp: Date
    let mediaKind: SupportedMediaKind
    let originalBytes: Int64
    let outputBytes: Int64
    let bytesSaved: Int64
    let outcome: OptimizationOutcome

    init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        mediaKind: SupportedMediaKind,
        originalBytes: Int64,
        outputBytes: Int64,
        outcome: OptimizationOutcome
    ) {
        self.id = id
        self.timestamp = timestamp
        self.mediaKind = mediaKind
        self.originalBytes = originalBytes
        self.outputBytes = outputBytes
        self.bytesSaved = max(0, originalBytes - outputBytes)
        self.outcome = outcome
    }
}

struct KindStats: Equatable, Sendable {
    var fileCount: Int = 0
    var bytesSaved: Int64 = 0
}

struct MonthlyStats: Identifiable, Equatable, Sendable {
    let year: Int
    let month: Int
    var fileCount: Int
    var bytesSaved: Int64
    var byKind: [SupportedMediaKind: Int]

    var id: String { "\(year)-\(month)" }

    var displayLabel: String {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = 1
        guard let date = Calendar.current.date(from: components) else {
            return "\(month)/\(year)"
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter.string(from: date)
    }
}

struct StatsSummary: Equatable, Sendable {
    var totalFilesProcessed: Int = 0
    var totalBytesSaved: Int64 = 0
    var byKind: [SupportedMediaKind: KindStats] = [:]
    var monthly: [MonthlyStats] = []

    func stats(for kind: SupportedMediaKind) -> KindStats {
        byKind[kind] ?? KindStats()
    }

    static func make(from records: [OptimizationRecord], calendar: Calendar = .current) -> StatsSummary {
        var summary = StatsSummary()
        var monthlyBuckets: [String: MonthlyStats] = [:]

        for record in records {
            summary.totalFilesProcessed += 1
            summary.totalBytesSaved += record.bytesSaved

            var kindStats = summary.byKind[record.mediaKind] ?? KindStats()
            kindStats.fileCount += 1
            kindStats.bytesSaved += record.bytesSaved
            summary.byKind[record.mediaKind] = kindStats

            let components = calendar.dateComponents([.year, .month], from: record.timestamp)
            guard let year = components.year, let month = components.month else { continue }
            let key = "\(year)-\(month)"
            var bucket = monthlyBuckets[key] ?? MonthlyStats(
                year: year,
                month: month,
                fileCount: 0,
                bytesSaved: 0,
                byKind: [:]
            )
            bucket.fileCount += 1
            bucket.bytesSaved += record.bytesSaved
            bucket.byKind[record.mediaKind, default: 0] += 1
            monthlyBuckets[key] = bucket
        }

        summary.monthly = monthlyBuckets.values.sorted {
            if $0.year != $1.year { return $0.year > $1.year }
            return $0.month > $1.month
        }

        return summary
    }
}

extension SupportedMediaKind {
    var statsDisplayName: String {
        switch self {
        case .image: return "Photos"
        case .video: return "Videos"
        case .pdf: return "PDFs"
        case .gif: return "GIFs"
        case .unsupported: return "Other"
        }
    }

    static var statsKinds: [SupportedMediaKind] {
        [.image, .video, .pdf, .gif]
    }
}

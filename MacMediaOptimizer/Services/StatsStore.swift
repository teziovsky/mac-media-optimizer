import Foundation

@MainActor
final class StatsStore: ObservableObject {
    @Published private(set) var records: [OptimizationRecord] = []

    private let fileURL: URL
    private let calendar = Calendar.current

    init(fileManager: FileManager = .default) {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        let directory = appSupport.appendingPathComponent("MacMediaOptimizer", isDirectory: true)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        fileURL = directory.appendingPathComponent("optimization-stats.json")
        records = Self.loadRecords(from: fileURL)
    }

    func record(
        mediaKind: SupportedMediaKind,
        originalBytes: Int64,
        outputBytes: Int64,
        outcome: OptimizationOutcome
    ) {
        let record = OptimizationRecord(
            mediaKind: mediaKind,
            originalBytes: originalBytes,
            outputBytes: outputBytes,
            outcome: outcome
        )
        records.append(record)
        persist()
    }

    func summary() -> StatsSummary {
        StatsSummary.make(from: records, calendar: calendar)
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(records) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    private static func loadRecords(from url: URL) -> [OptimizationRecord] {
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([OptimizationRecord].self, from: data) else {
            return []
        }
        return decoded
    }
}

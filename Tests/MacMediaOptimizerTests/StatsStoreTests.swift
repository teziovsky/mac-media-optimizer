import XCTest
@testable import MacMediaOptimizer

final class StatsStoreTests: XCTestCase {
    func testSummaryAggregatesByKindAndMonth() {
        let calendar = Calendar(identifier: .gregorian)
        var components = DateComponents()
        components.year = 2026
        components.month = 3
        components.day = 15
        let marchDate = calendar.date(from: components)!

        components.month = 4
        let aprilDate = calendar.date(from: components)!

        let records = [
            OptimizationRecord(
                timestamp: marchDate,
                mediaKind: .image,
                originalBytes: 1_000,
                outputBytes: 400,
                outcome: .completed
            ),
            OptimizationRecord(
                timestamp: marchDate,
                mediaKind: .video,
                originalBytes: 5_000,
                outputBytes: 2_000,
                outcome: .completed
            ),
            OptimizationRecord(
                timestamp: aprilDate,
                mediaKind: .pdf,
                originalBytes: 800,
                outputBytes: 800,
                outcome: .skipped
            )
        ]

        let summary = StatsSummary.make(from: records, calendar: calendar)

        XCTAssertEqual(summary.totalFilesProcessed, 3)
        XCTAssertEqual(summary.totalBytesSaved, 3_600)
        XCTAssertEqual(summary.stats(for: .image).fileCount, 1)
        XCTAssertEqual(summary.stats(for: .video).fileCount, 1)
        XCTAssertEqual(summary.stats(for: .pdf).fileCount, 1)
        XCTAssertEqual(summary.monthly.count, 2)
        XCTAssertEqual(summary.monthly.first?.year, 2026)
        XCTAssertEqual(summary.monthly.first?.month, 4)
        XCTAssertEqual(summary.monthly.first?.fileCount, 1)
    }

    func testSkippedRecordsCountWithZeroSavings() {
        let record = OptimizationRecord(
            mediaKind: .gif,
            originalBytes: 500,
            outputBytes: 500,
            outcome: .skipped
        )

        let summary = StatsSummary.make(from: [record])

        XCTAssertEqual(summary.totalFilesProcessed, 1)
        XCTAssertEqual(summary.totalBytesSaved, 0)
        XCTAssertEqual(summary.stats(for: .gif).fileCount, 1)
    }
}

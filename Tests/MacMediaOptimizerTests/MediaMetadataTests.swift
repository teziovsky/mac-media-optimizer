import XCTest
@testable import MacMediaOptimizer

final class MediaDimensionsTests: XCTestCase {
    func testDisplayStringFormatsDimensions() {
        let dimensions = MediaDimensions(width: 3546, height: 2304)
        XCTAssertEqual(dimensions.displayString, "3546×2304")
    }
}

final class ByteCountFormattingTests: XCTestCase {
    func testCompactStringRemovesSpaces() {
        let formatted = ByteCountFormatting.compactString(for: 119_000_000)
        XCTAssertFalse(formatted.contains(" "))
    }
}

@MainActor
final class OptimizationCoordinatorCancelJobTests: XCTestCase {
    func testCancelPendingJobRemovesIt() throws {
        let coordinator = OptimizationCoordinator(statsStore: StatsStore())
        coordinator.enqueue(urls: [URL(fileURLWithPath: "/tmp/test.png")])
        let jobID = try XCTUnwrap(coordinator.jobs.first?.id)

        coordinator.cancelJob(id: jobID)

        XCTAssertTrue(coordinator.jobs.isEmpty)
    }

    func testCancelUnknownJobIsNoOp() {
        let coordinator = OptimizationCoordinator(statsStore: StatsStore())
        coordinator.cancelJob(id: UUID())
        XCTAssertTrue(coordinator.jobs.isEmpty)
    }
}

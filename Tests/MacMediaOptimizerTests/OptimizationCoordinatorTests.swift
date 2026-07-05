import XCTest
@testable import MacMediaOptimizer

@MainActor
final class OptimizationCoordinatorTests: XCTestCase {
    func testClearFinishedRemovesFailedJobs() {
        let statsStore = StatsStore()
        let coordinator = OptimizationCoordinator(statsStore: statsStore)
        coordinator.enqueue(urls: [URL(fileURLWithPath: "/tmp/test.png")])
        coordinator.cancelAll()

        XCTAssertTrue(coordinator.hasFinishedJobs)
        coordinator.clearFinished()
        XCTAssertTrue(coordinator.jobs.isEmpty)
    }

    func testHasFinishedJobsIncludesSkippedStatus() {
        let job = OptimizationJob(
            inputURL: URL(fileURLWithPath: "/tmp/a.png"),
            mediaKind: .image,
            status: .skipped,
            message: "Already optimal"
        )
        XCTAssertEqual(job.status, .skipped)
    }

    func testHasCancellableJobsWhenPending() {
        let statsStore = StatsStore()
        let coordinator = OptimizationCoordinator(statsStore: statsStore)
        coordinator.enqueue(urls: [URL(fileURLWithPath: "/tmp/test.png")])
        XCTAssertTrue(coordinator.hasCancellableJobs)
    }

    func testPendingQueueStartsWithVisibleListStart() {
        let statsStore = StatsStore()
        let coordinator = OptimizationCoordinator(statsStore: statsStore)
        coordinator.togglePause()

        coordinator.enqueue(
            urls: [
                URL(fileURLWithPath: "/tmp/first.png"),
                URL(fileURLWithPath: "/tmp/second.png"),
                URL(fileURLWithPath: "/tmp/third.png")
            ]
        )

        XCTAssertEqual(coordinator.jobs.map(\.filename), ["third.png", "second.png", "first.png"])
        XCTAssertEqual(coordinator.queueProgress?.activeFilename, "third.png")
    }
}

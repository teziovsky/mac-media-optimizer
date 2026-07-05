import XCTest
@testable import MacMediaOptimizer

@MainActor
final class ProcessAssignmentCoordinatorTests: XCTestCase {
    func testEnqueueStoresProcessAssignmentOnJob() {
        let statsStore = StatsStore()
        let coordinator = OptimizationCoordinator(statsStore: statsStore)
        let pipelineID = UUID()
        let url = URL(fileURLWithPath: "/tmp/test.png")

        coordinator.enqueue(
            urls: [url],
            processAssignment: .pipeline(pipelineID),
            processLabel: "Custom"
        )

        XCTAssertEqual(coordinator.jobs.count, 1)
        XCTAssertEqual(coordinator.jobs.first?.processAssignment, .pipeline(pipelineID))
        XCTAssertEqual(coordinator.jobs.first?.processLabel, "Custom")
    }

    func testEnqueueDefaultsToStandardAssignment() {
        let statsStore = StatsStore()
        let coordinator = OptimizationCoordinator(statsStore: statsStore)
        let url = URL(fileURLWithPath: "/tmp/test.png")

        coordinator.enqueue(urls: [url])

        XCTAssertEqual(coordinator.jobs.first?.processAssignment, .standard)
        XCTAssertEqual(coordinator.jobs.first?.processLabel, "Standard optimization")
    }
}

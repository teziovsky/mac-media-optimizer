import XCTest

@testable import MacMediaOptimizer

final class FloatingJobTilesLayoutTests: XCTestCase {
    func testLayoutShowsAllJobsWhenTheyFit() {
        let jobs = makeJobs(count: 3)

        let layout = FloatingJobTilesLayout(
            jobs: jobs,
            availableHeight: 320,
            tileHeight: 100,
            spacing: 10
        )

        XCTAssertEqual(layout.visibleJobs.map(\.id), jobs.map(\.id))
        XCTAssertTrue(layout.hiddenJobs.isEmpty)
        XCTAssertEqual(layout.stackCount, 0)
        XCTAssertEqual(layout.renderedSlotCount, 3)
    }

    func testLayoutReservesLastSlotForStackWhenOverflowing() {
        let jobs = makeJobs(count: 5)

        let layout = FloatingJobTilesLayout(
            jobs: jobs,
            availableHeight: 320,
            tileHeight: 100,
            spacing: 10
        )

        XCTAssertEqual(layout.visibleJobs.map(\.id), jobs.prefix(2).map(\.id))
        XCTAssertEqual(layout.hiddenJobs.map(\.id), jobs.dropFirst(2).map(\.id))
        XCTAssertEqual(layout.stackCount, 3)
        XCTAssertEqual(layout.renderedSlotCount, 3)
    }

    func testLayoutKeepsAJobBeforeStackWhenSingleSlotOverflows() {
        let jobs = makeJobs(count: 3)

        let layout = FloatingJobTilesLayout(
            jobs: jobs,
            availableHeight: 100,
            tileHeight: 100,
            spacing: 10
        )

        XCTAssertEqual(layout.visibleJobs.map(\.id), jobs.prefix(1).map(\.id))
        XCTAssertEqual(layout.hiddenJobs.map(\.id), jobs.dropFirst(1).map(\.id))
        XCTAssertEqual(layout.stackCount, 2)
        XCTAssertEqual(layout.renderedSlotCount, 2)
    }

    func testStackSlotIsLastWhenLayoutStartsAtTop() {
        let layout = FloatingJobTilesLayout(
            jobs: makeJobs(count: 5),
            availableHeight: 320,
            tileHeight: 100,
            spacing: 10
        )

        XCTAssertEqual(
            layout.offset(
                forSlotAt: layout.visibleJobs.count,
                verticalOrigin: .top,
                tileHeight: 100,
                spacing: 10
            ),
            220
        )
    }

    func testStackSlotIsLastWhenLayoutStartsAtBottom() {
        let layout = FloatingJobTilesLayout(
            jobs: makeJobs(count: 5),
            availableHeight: 320,
            tileHeight: 100,
            spacing: 10
        )

        XCTAssertEqual(
            layout.offset(
                forSlotAt: 0,
                verticalOrigin: .bottom,
                tileHeight: 100,
                spacing: 10
            ),
            220
        )
        XCTAssertEqual(
            layout.offset(
                forSlotAt: layout.visibleJobs.count,
                verticalOrigin: .bottom,
                tileHeight: 100,
                spacing: 10
            ),
            0
        )
    }

    func testAvailableTileCapacityIsUnchangedForWiderShelfLayouts() {
        let singleShelfHeight = ShelfTileLayout.shelfContentSize(for: 1).height
        let fourZoneShelfHeight = ShelfTileLayout.shelfContentSize(for: 4).height
        let singleShelfPanelHeight = FloatingJobTilesPanelController.maxPanelHeight(
            visibleFrameHeight: 760,
            shelfHeight: singleShelfHeight,
            margin: 24
        )
        let fourZoneShelfPanelHeight = FloatingJobTilesPanelController.maxPanelHeight(
            visibleFrameHeight: 760,
            shelfHeight: fourZoneShelfHeight,
            margin: 24
        )

        XCTAssertEqual(fourZoneShelfPanelHeight, singleShelfPanelHeight)
        XCTAssertEqual(
            FloatingJobTilesLayout.slotCapacity(availableHeight: fourZoneShelfPanelHeight),
            FloatingJobTilesLayout.slotCapacity(availableHeight: singleShelfPanelHeight)
        )
    }

    private func makeJobs(count: Int) -> [OptimizationJob] {
        (0..<count).map { index in
            OptimizationJob(
                id: UUID(),
                inputURL: URL(fileURLWithPath: "/tmp/file-\(index).png"),
                mediaKind: .image
            )
        }
    }
}

@MainActor
final class JobExpiryControllerStackingTests: XCTestCase {
    func testScheduleExpiryUsesConfiguredDismissDuration() throws {
        var jobs = [
            OptimizationJob(
                inputURL: URL(fileURLWithPath: "/tmp/file.png"),
                mediaKind: .image,
                status: .completed
            )
        ]
        let controller = JobExpiryController()
        let scheduledAt = Date()

        controller.scheduleExpiry(jobs: jobs, at: 0) { index, transform in
            var job = jobs[index]
            transform(&job)
            jobs[index] = job
        }

        let expiresAt = try XCTUnwrap(jobs[0].expiresAt)
        XCTAssertEqual(
            expiresAt.timeIntervalSince(scheduledAt),
            TimeInterval(AppSettings.shelfAutoDismissSeconds),
            accuracy: 0.5
        )
        controller.stopTimerIfIdle(jobs: [])
    }

    func testStackedJobPausesAndResumesExpiry() throws {
        let id = UUID()
        var jobs = [
            OptimizationJob(
                id: id,
                inputURL: URL(fileURLWithPath: "/tmp/file.png"),
                mediaKind: .image,
                status: .completed,
                expiresAt: Date().addingTimeInterval(60)
            )
        ]
        let controller = JobExpiryController()

        controller.setStackedJobIDs([id], jobs: &jobs)

        XCTAssertNil(jobs[0].expiresAt)
        let pausedRemaining = try XCTUnwrap(jobs[0].pausedExpiryRemaining)
        XCTAssertGreaterThan(pausedRemaining, 0)

        controller.setStackedJobIDs([], jobs: &jobs)

        XCTAssertNotNil(jobs[0].expiresAt)
        XCTAssertNil(jobs[0].pausedExpiryRemaining)
        controller.stopTimerIfIdle(jobs: [])
    }

    func testUnstackingRestartsExpiryTimer() {
        let id = UUID()
        var jobs = [
            OptimizationJob(
                id: id,
                inputURL: URL(fileURLWithPath: "/tmp/file.png"),
                mediaKind: .image,
                status: .completed,
                expiresAt: Date().addingTimeInterval(60)
            )
        ]
        let controller = JobExpiryController()

        controller.setStackedJobIDs([id], jobs: &jobs)
        XCTAssertFalse(controller.isExpiryTimerRunning)

        controller.setStackedJobIDs([], jobs: &jobs)

        XCTAssertTrue(controller.isExpiryTimerRunning)
        controller.stopTimerIfIdle(jobs: [])
    }

    func testExpiredJobIDsOnlyIncludesElapsedCountdowns() {
        let expiredID = UUID()
        let activeID = UUID()
        let now = Date()
        let jobs = [
            OptimizationJob(
                id: expiredID,
                inputURL: URL(fileURLWithPath: "/tmp/expired.png"),
                mediaKind: .image,
                status: .completed,
                expiresAt: now
            ),
            OptimizationJob(
                id: activeID,
                inputURL: URL(fileURLWithPath: "/tmp/active.png"),
                mediaKind: .image,
                status: .completed,
                expiresAt: now.addingTimeInterval(1)
            ),
        ]
        let controller = JobExpiryController()

        XCTAssertEqual(controller.expiredJobIDs(from: jobs, now: now), [expiredID])
    }
}

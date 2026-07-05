import Foundation

@MainActor
final class JobExpiryController {
    private var expiryTimer: Timer?
    private var stackedJobIDs: Set<UUID> = []

    func scheduleExpiry(
        jobs: [OptimizationJob],
        at index: Int,
        updateJob: (Int, (inout OptimizationJob) -> Void) -> Void
    ) {
        let seconds = AppSettings.shelfAutoDismissSeconds
        guard seconds > 0 else { return }
        guard jobs.indices.contains(index) else { return }
        updateJob(index) { job in
            guard job.status == .completed || job.status == .skipped || job.status == .failed else {
                return
            }
            job.expiresAt = Date().addingTimeInterval(TimeInterval(seconds))
            job.pausedExpiryRemaining = nil
        }
        startTimerIfNeeded(jobs: jobs)
    }

    func pauseExpiry(
        jobs: [OptimizationJob],
        jobID: UUID,
        updateJob: (Int, (inout OptimizationJob) -> Void) -> Void
    ) {
        guard let index = jobs.firstIndex(where: { $0.id == jobID }) else { return }
        let expiresAt = jobs[index].expiresAt
        updateJob(index) { job in
            guard let expiresAt else { return }
            let remaining = expiresAt.timeIntervalSinceNow
            guard remaining > 0 else { return }
            job.pausedExpiryRemaining = remaining
            job.expiresAt = nil
        }
        stopTimerIfIdle(jobs: jobs)
    }

    func resumeExpiry(
        jobs: [OptimizationJob],
        jobID: UUID,
        updateJob: (Int, (inout OptimizationJob) -> Void) -> Void
    ) {
        guard let index = jobs.firstIndex(where: { $0.id == jobID }) else { return }
        let job = jobs[index]
        guard job.status == .completed || job.status == .skipped || job.status == .failed else {
            return
        }
        guard let remaining = job.pausedExpiryRemaining, remaining > 0 else { return }
        updateJob(index) { job in
            job.expiresAt = Date().addingTimeInterval(remaining)
            job.pausedExpiryRemaining = nil
        }
        startTimerIfNeeded(jobs: jobs)
    }

    var isExpiryTimerRunning: Bool {
        expiryTimer != nil
    }

    func isStacked(jobID: UUID) -> Bool {
        stackedJobIDs.contains(jobID)
    }

    func setStackedJobIDs(_ jobIDs: [UUID], jobs: inout [OptimizationJob]) {
        let currentJobIDs = Set(jobs.map(\.id))
        let nextStackedJobIDs = Set(jobIDs).intersection(currentJobIDs)
        let newlyStackedJobIDs = nextStackedJobIDs.subtracting(stackedJobIDs)
        let newlyUnstackedJobIDs = stackedJobIDs.subtracting(nextStackedJobIDs)

        guard !newlyStackedJobIDs.isEmpty || !newlyUnstackedJobIDs.isEmpty else {
            stackedJobIDs = nextStackedJobIDs
            return
        }

        stackedJobIDs = nextStackedJobIDs

        for jobID in newlyStackedJobIDs {
            pauseExpiryForStackedJob(jobID: jobID, jobs: &jobs)
        }

        for jobID in newlyUnstackedJobIDs {
            resumeExpiryForUnstackedJob(jobID: jobID, jobs: &jobs)
        }

        startTimerIfNeeded(jobs: jobs)
        stopTimerIfIdle(jobs: jobs)
    }

    func pauseExpiryIfStacked(jobs: inout [OptimizationJob], jobID: UUID) {
        guard stackedJobIDs.contains(jobID) else { return }
        pauseExpiryForStackedJob(jobID: jobID, jobs: &jobs)
        stopTimerIfIdle(jobs: jobs)
    }

    func pruneStackedJobIDs(jobs: [OptimizationJob]) {
        let currentJobIDs = Set(jobs.map(\.id))
        stackedJobIDs.formIntersection(currentJobIDs)
    }

    func stopTimerIfIdle(jobs: [OptimizationJob]) {
        let hasExpiringJobs = jobs.contains { $0.expiresAt != nil }
        guard !hasExpiringJobs else { return }
        expiryTimer?.invalidate()
        expiryTimer = nil
    }

    func expiredJobIDs(from jobs: [OptimizationJob], now: Date = Date()) -> [UUID] {
        jobs.compactMap { job -> UUID? in
            guard let expiresAt = job.expiresAt, expiresAt <= now else { return nil }
            return job.id
        }
    }

    private func startTimerIfNeeded(jobs: [OptimizationJob]) {
        guard expiryTimer == nil else { return }
        expiryTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.onTimerTick?()
            }
        }
    }

    var onTimerTick: (() -> Void)?

    private func pauseExpiryForStackedJob(jobID: UUID, jobs: inout [OptimizationJob]) {
        guard let index = jobs.firstIndex(where: { $0.id == jobID }) else { return }
        guard let expiresAt = jobs[index].expiresAt else { return }
        let remaining = expiresAt.timeIntervalSinceNow
        guard remaining > 0 else { return }
        jobs[index].pausedExpiryRemaining = remaining
        jobs[index].expiresAt = nil
    }

    private func resumeExpiryForUnstackedJob(jobID: UUID, jobs: inout [OptimizationJob]) {
        guard let index = jobs.firstIndex(where: { $0.id == jobID }) else { return }
        let job = jobs[index]
        guard job.status == .completed || job.status == .skipped || job.status == .failed else {
            return
        }
        guard let remaining = job.pausedExpiryRemaining, remaining > 0 else { return }
        jobs[index].expiresAt = Date().addingTimeInterval(remaining)
        jobs[index].pausedExpiryRemaining = nil
    }
}

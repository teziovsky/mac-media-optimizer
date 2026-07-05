import Foundation

enum OptimizationCoordinatorError: LocalizedError {
    case unsupportedFile
    case missingDependency(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedFile:
            return "This file type is not supported."
        case .missingDependency(let message):
            return message
        }
    }
}

struct QueueProgress: Equatable {
    var completed: Int
    var total: Int
    var activeFilename: String
}

@MainActor
final class OptimizationCoordinator: ObservableObject {
    @Published private(set) var jobs: [OptimizationJob] = []
    @Published private(set) var isProcessing = false
    @Published private(set) var isPaused = false
    @Published private(set) var lifetimeBytesSaved: Int64 = AppSettings.lifetimeBytesSaved
    @Published private(set) var queueProgress: QueueProgress?

    private let statsStore: StatsStore
    private let expiryController = JobExpiryController()
    private var pendingQueue: [UUID] = []
    private var batchTotal = 0
    private var batchCompleted = 0
    private var processingTask: Task<Void, Never>?
    private var runningJobID: UUID?
    private var cancelledRunningJobID: UUID?
    private let sleepAssertion = SleepAssertion()

    init(statsStore: StatsStore) {
        self.statsStore = statsStore
        expiryController.onTimerTick = { [weak self] in
            self?.removeExpiredJobs()
        }
    }

    var hasFinishedJobs: Bool {
        jobs.contains { job in
            job.status == .completed || job.status == .skipped || job.status == .failed
        }
    }

    var hasCompletedJobs: Bool {
        jobs.contains { $0.status == .completed }
    }

    var hasCancellableJobs: Bool {
        isProcessing || jobs.contains { $0.status == .pending }
    }

    func enqueue(
        urls: [URL], processAssignment: ProcessAssignment = .standard, processLabel: String? = nil
    ) {
        let supported = urls.filter {
            MediaTypeDetector.isSupported($0) && !OutputPathBuilder.isGeneratedOutput(for: $0)
        }
        guard !supported.isEmpty else { return }

        let pipelines = AppSettings.processingPipelines
        let resolvedLabel = processLabel ?? processAssignment.displayName(pipelines: pipelines)

        var added = 0
        for url in supported {
            if jobs.contains(where: {
                $0.inputURL == url && ($0.status == .pending || $0.status == .running)
            }) {
                continue
            }
            let mediaKind = MediaTypeDetector.mediaKind(for: url)
            let job = OptimizationJob(
                inputURL: url,
                mediaKind: mediaKind,
                processAssignment: processAssignment,
                processLabel: resolvedLabel,
                originalBytes: MediaTypeDetector.fileSize(at: url),
                originalDimensions: MediaMetadata.dimensions(for: url, mediaKind: mediaKind)
            )
            jobs.insert(job, at: 0)
            pendingQueue.insert(job.id, at: 0)
            added += 1
        }

        guard added > 0 else { return }

        if batchTotal == 0 {
            batchTotal = added
            batchCompleted = 0
        } else {
            batchTotal += added
        }
        updateQueueProgress(
            activeFilename: pendingQueue.first.flatMap { jobID in
                jobs.first(where: { $0.id == jobID })?.filename
            } ?? "")

        startProcessingIfNeeded()
    }

    func cancelAll() {
        processingTask?.cancel()
        processingTask = nil
        runningJobID = nil
        cancelledRunningJobID = nil
        CLIProcessRunner.terminateActive()
        VideoOptimizer.cancelActiveExport()
        isProcessing = false
        queueProgress = nil
        batchTotal = 0
        batchCompleted = 0
        for index in jobs.indices
        where jobs[index].status == .running || jobs[index].status == .pending {
            updateJob(at: index) { job in
                job.status = .failed
                job.message = "Cancelled"
            }
        }
        pendingQueue.removeAll()
        sleepAssertion.release()
    }

    func cancelJob(id: UUID) {
        guard let index = jobs.firstIndex(where: { $0.id == id }) else { return }
        let job = jobs[index]

        switch job.status {
        case .pending:
            pendingQueue.removeAll { $0 == id }
            jobs.removeAll { $0.id == id }
            expiryController.pruneStackedJobIDs(jobs: jobs)
            expiryController.stopTimerIfIdle(jobs: jobs)
        case .running:
            cancelledRunningJobID = id
            markFailed(jobID: id, message: "Cancelled")
            CLIProcessRunner.terminateActive()
            VideoOptimizer.cancelActiveExport()
        default:
            removeJob(id: id)
        }
    }

    func togglePause() {
        isPaused.toggle()
        if !isPaused {
            startProcessingIfNeeded()
        }
    }

    func clearFinished() {
        jobs.removeAll { job in
            job.status == .completed || job.status == .skipped || job.status == .failed
        }
        expiryController.pruneStackedJobIDs(jobs: jobs)
        expiryController.stopTimerIfIdle(jobs: jobs)
    }

    func clearCompleted() {
        jobs.removeAll { $0.status == .completed }
        expiryController.pruneStackedJobIDs(jobs: jobs)
        expiryController.stopTimerIfIdle(jobs: jobs)
    }

    func removeJob(id: UUID) {
        guard let index = jobs.firstIndex(where: { $0.id == id }) else { return }
        let job = jobs[index]

        if job.status == .pending {
            pendingQueue.removeAll { $0 == job.id }
        }

        jobs.removeAll { $0.id == id }
        expiryController.pruneStackedJobIDs(jobs: jobs)
        expiryController.stopTimerIfIdle(jobs: jobs)
    }

    private func scheduleExpiry(at index: Int) {
        guard jobs.indices.contains(index) else { return }
        let jobID = jobs[index].id
        expiryController.scheduleExpiry(jobs: jobs, at: index, updateJob: updateJob(at:_:))
        expiryController.pauseExpiryIfStacked(jobs: &jobs, jobID: jobID)
    }

    private func scheduleExpiry(jobID: UUID) {
        guard let index = jobs.firstIndex(where: { $0.id == jobID }) else { return }
        scheduleExpiry(at: index)
    }

    private func removeExpiredJobs() {
        let expiredIDs = expiryController.expiredJobIDs(from: jobs)
        for id in expiredIDs {
            removeJob(id: id)
        }
        expiryController.pruneStackedJobIDs(jobs: jobs)
    }

    private func updateJob(at index: Int, _ transform: (inout OptimizationJob) -> Void) {
        guard jobs.indices.contains(index) else { return }
        var job = jobs[index]
        transform(&job)
        jobs[index] = job
    }

    private func updateJob(id: UUID, _ transform: (inout OptimizationJob) -> Void) {
        guard let index = jobs.firstIndex(where: { $0.id == id }) else { return }
        updateJob(at: index, transform)
    }

    private func updateQueueProgress(activeFilename: String) {
        guard batchTotal > 0 else {
            queueProgress = nil
            return
        }
        queueProgress = QueueProgress(
            completed: batchCompleted,
            total: batchTotal,
            activeFilename: activeFilename
        )
    }

    private func finishBatchIfNeeded() {
        guard pendingQueue.isEmpty, !isProcessing else { return }
        batchTotal = 0
        batchCompleted = 0
        queueProgress = nil
    }

    private func startProcessingIfNeeded() {
        guard !isProcessing, !isPaused, !pendingQueue.isEmpty else { return }
        isProcessing = true

        if pendingQueue.count >= 3 {
            sleepAssertion.acquire(reason: "Optimizing \(pendingQueue.count) files")
        }

        processingTask = Task {
            defer {
                sleepAssertion.release()
                isProcessing = false
                processingTask = nil
                finishBatchIfNeeded()
            }

            while !Task.isCancelled, !isPaused, !pendingQueue.isEmpty {
                let jobID = pendingQueue.removeFirst()
                let filename = jobs.first(where: { $0.id == jobID })?.filename ?? ""
                updateQueueProgress(activeFilename: filename)
                await process(jobID: jobID)
                batchCompleted += 1
                let nextFilename =
                    pendingQueue.first.flatMap { id in
                        jobs.first(where: { $0.id == id })?.filename
                    } ?? ""
                updateQueueProgress(activeFilename: nextFilename)
            }
        }
    }

    private func process(jobID: UUID) async {
        guard let index = jobs.firstIndex(where: { $0.id == jobID }) else { return }
        let job = jobs[index]
        let url = job.inputURL
        runningJobID = jobID
        defer { runningJobID = nil }
        updateJob(id: jobID) { $0.status = .running }

        let preset = AppSettings.compressionPreset
        let saveMode = AppSettings.saveMode
        let originalBytes = job.originalBytes
        let mediaKind = job.mediaKind
        let processAssignment = job.processAssignment
        let processLabel = job.processLabel

        if let validationMessage = OptimizationJobProcessor.validatePipelineAssignment(
            mediaKind: mediaKind,
            processAssignment: processAssignment,
            processLabel: processLabel
        ) {
            markFailed(jobID: jobID, message: validationMessage)
            return
        }

        if let dependencyMessage = OptimizationJobProcessor.missingDependencyMessage(for: mediaKind)
        {
            markFailed(jobID: jobID, message: dependencyMessage)
            return
        }

        var pipelineCleanupURLs: [URL] = []
        defer {
            for cleanupURL in pipelineCleanupURLs {
                try? FileManager.default.removeItem(at: cleanupURL)
            }
        }

        do {
            try await performOptimization(
                jobID: jobID,
                inputURL: url,
                preset: preset,
                saveMode: saveMode,
                originalBytes: originalBytes,
                mediaKind: mediaKind,
                processAssignment: processAssignment,
                pipelineCleanupURLs: &pipelineCleanupURLs
            )
        } catch {
            handleProcessError(
                error,
                jobID: jobID,
                processAssignment: processAssignment,
                processLabel: processLabel
            )
        }
    }

    private func performOptimization(
        jobID: UUID,
        inputURL url: URL,
        preset: CompressionPreset,
        saveMode: SaveMode,
        originalBytes: Int64,
        mediaKind: SupportedMediaKind,
        processAssignment: ProcessAssignment,
        pipelineCleanupURLs: inout [URL]
    ) async throws {
        var optimizerInputURL = url
        var outputExtension: String?

        _ = url.startAccessingSecurityScopedResource()
        defer { url.stopAccessingSecurityScopedResource() }

        if let pipeline = AppSettings.resolvedPipeline(for: processAssignment) {
            let pipelineResult = try ImagePipelineProcessor.process(
                inputURL: url,
                pipeline: pipeline,
                preset: preset
            )
            optimizerInputURL = pipelineResult.processedURL
            outputExtension = pipelineResult.outputExtension
            pipelineCleanupURLs = pipelineResult.cleanupURLs
        }

        let originalExtension = url.pathExtension.lowercased()
        let formatChanged =
            outputExtension.map {
                !$0.isEmpty && $0.lowercased() != originalExtension
            } ?? false
        let effectiveSaveMode: SaveMode =
            (saveMode == .replaceInPlace && formatChanged)
            ? .copyWithSuffix
            : saveMode

        let outputURL = OutputPathBuilder.outputURL(
            for: url,
            saveMode: effectiveSaveMode,
            outputExtension: outputExtension
        )

        try await OptimizationJobProcessor.runOptimizer(
            inputURL: optimizerInputURL,
            outputURL: outputURL,
            mediaKind: mediaKind,
            preset: preset
        )

        guard cancelledRunningJobID != jobID else {
            throw CLIProcessError.cancelled
        }

        let outputBytes = MediaTypeDetector.fileSize(at: outputURL)
        let savingsRatio =
            originalBytes > 0
            ? Double(originalBytes - outputBytes) / Double(originalBytes)
            : 0
        if savingsRatio < 0.01 && originalBytes > 0 {
            try? FileManager.default.removeItem(at: outputURL)
            updateJob(id: jobID) { job in
                job.status = .skipped
                job.outputBytes = originalBytes
                job.outputDimensions = job.originalDimensions
                job.message = "Already optimal"
            }
            statsStore.record(
                mediaKind: mediaKind,
                originalBytes: originalBytes,
                outputBytes: originalBytes,
                outcome: .skipped
            )
            scheduleExpiry(jobID: jobID)
            return
        }

        var finalURL = outputURL
        if effectiveSaveMode == .replaceInPlace {
            try OutputPathBuilder.commitReplaceInPlace(tempURL: outputURL, inputURL: url)
            finalURL = url
        }

        try? FileDatePreservation.copyDates(from: url, to: finalURL)

        updateJob(id: jobID) { job in
            job.status = .completed
            job.outputURL = finalURL
            job.outputBytes = outputBytes
            job.outputDimensions =
                MediaMetadata.dimensions(for: finalURL, mediaKind: mediaKind)
                ?? job.originalDimensions
        }
        scheduleExpiry(jobID: jobID)
        let saved = max(0, originalBytes - outputBytes)
        AppSettings.lifetimeBytesSaved += saved
        lifetimeBytesSaved = AppSettings.lifetimeBytesSaved
        statsStore.record(
            mediaKind: mediaKind,
            originalBytes: originalBytes,
            outputBytes: outputBytes,
            outcome: .completed
        )
    }

    private func handleProcessError(
        _ error: Error,
        jobID: UUID,
        processAssignment: ProcessAssignment,
        processLabel: String
    ) {
        if Task.isCancelled
            || OptimizationJobProcessor.isCancellation(
                error,
                jobID: jobID,
                cancelledRunningJobID: cancelledRunningJobID
            )
        {
            cancelledRunningJobID = nil
            markFailed(jobID: jobID, message: "Cancelled")
            return
        }

        let message: String
        if case .pipeline = processAssignment {
            message = "\(processLabel): \(error.localizedDescription)"
        } else {
            message = error.localizedDescription
        }
        markFailed(jobID: jobID, message: message)
    }

    private func markFailed(jobID: UUID, message: String) {
        updateJob(id: jobID) { job in
            job.status = .failed
            job.message = message
        }
        scheduleExpiry(jobID: jobID)
    }
}

extension OptimizationCoordinator {
    func pauseExpiry(jobID: UUID) {
        guard let index = jobs.firstIndex(where: { $0.id == jobID }) else { return }
        guard jobs[index].expiresAt != nil else { return }
        expiryController.pauseExpiry(jobs: jobs, jobID: jobID, updateJob: updateJob(at:_:))
        expiryController.stopTimerIfIdle(jobs: jobs)
    }

    func resumeExpiry(jobID: UUID) {
        guard !expiryController.isStacked(jobID: jobID) else { return }
        guard let index = jobs.firstIndex(where: { $0.id == jobID }) else { return }
        guard jobs[index].pausedExpiryRemaining != nil else { return }
        expiryController.resumeExpiry(jobs: jobs, jobID: jobID, updateJob: updateJob(at:_:))
    }

    func setStackedJobIDs(_ jobIDs: [UUID]) {
        expiryController.setStackedJobIDs(jobIDs, jobs: &jobs)
    }
}

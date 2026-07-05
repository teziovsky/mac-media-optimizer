import Foundation

enum OptimizationCoordinatorError: LocalizedError {
    case unsupportedFile
    case missingDependency(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedFile:
            return "This file type is not supported."
        case let .missingDependency(message):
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

    private var pendingQueue: [URL] = []
    private var batchTotal = 0
    private var batchCompleted = 0
    private var processingTask: Task<Void, Never>?
    private let sleepAssertion = SleepAssertion()

    var hasFinishedJobs: Bool {
        jobs.contains { job in
            job.status == .completed || job.status == .skipped || job.status == .failed
        }
    }

    func enqueue(urls: [URL]) {
        let supported = urls.filter { MediaTypeDetector.isSupported($0) }
        guard !supported.isEmpty else { return }

        var added = 0
        for url in supported {
            if jobs.contains(where: { $0.inputURL == url && ($0.status == .pending || $0.status == .running) }) {
                continue
            }
            let job = OptimizationJob(
                inputURL: url,
                mediaKind: MediaTypeDetector.mediaKind(for: url),
                originalBytes: MediaTypeDetector.fileSize(at: url)
            )
            jobs.insert(job, at: 0)
            pendingQueue.append(url)
            added += 1
        }

        guard added > 0 else { return }

        if batchTotal == 0 {
            batchTotal = added
            batchCompleted = 0
        } else {
            batchTotal += added
        }
        updateQueueProgress(activeFilename: pendingQueue.first?.lastPathComponent ?? "")

        startProcessingIfNeeded()
    }

    func cancelAll() {
        processingTask?.cancel()
        processingTask = nil
        isProcessing = false
        queueProgress = nil
        batchTotal = 0
        batchCompleted = 0
        for index in jobs.indices where jobs[index].status == .running || jobs[index].status == .pending {
            updateJob(at: index) { job in
                job.status = .failed
                job.message = "Cancelled"
            }
        }
        pendingQueue.removeAll()
        sleepAssertion.release()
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
    }

    private func updateJob(at index: Int, _ transform: (inout OptimizationJob) -> Void) {
        guard jobs.indices.contains(index) else { return }
        var job = jobs[index]
        transform(&job)
        jobs[index] = job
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
                let url = pendingQueue.removeFirst()
                updateQueueProgress(activeFilename: url.lastPathComponent)
                await process(url: url)
                batchCompleted += 1
                updateQueueProgress(activeFilename: pendingQueue.first?.lastPathComponent ?? "")
            }
        }
    }

    private func process(url: URL) async {
        guard let index = jobs.firstIndex(where: { $0.inputURL == url }) else { return }
        updateJob(at: index) { $0.status = .running }

        let preset = AppSettings.compressionPreset
        let saveMode = AppSettings.saveMode
        let originalBytes = jobs[index].originalBytes
        let mediaKind = jobs[index].mediaKind

        let missing = ToolDependencyManager.missingRequiredTools(
            for: mediaKind,
            configuredPaths: AppSettings.toolPaths
        )
        if !missing.isEmpty {
            updateJob(at: index) { job in
                job.status = .failed
                job.message = "Missing: \(missing.map(\.displayName).joined(separator: ", "))"
            }
            return
        }

        let outputURL = OutputPathBuilder.outputURL(for: url, saveMode: saveMode)

        do {
            _ = url.startAccessingSecurityScopedResource()
            defer { url.stopAccessingSecurityScopedResource() }

            try await runOptimizer(
                inputURL: url,
                outputURL: outputURL,
                mediaKind: mediaKind,
                preset: preset
            )

            let outputBytes = MediaTypeDetector.fileSize(at: outputURL)
            if outputBytes >= originalBytes && originalBytes > 0 {
                try? FileManager.default.removeItem(at: outputURL)
                updateJob(at: index) { job in
                    job.status = .skipped
                    job.outputBytes = originalBytes
                    job.message = "Already optimal"
                }
                return
            }

            var finalURL = outputURL
            if saveMode == .replaceInPlace {
                try OutputPathBuilder.commitReplaceInPlace(tempURL: outputURL, inputURL: url)
                finalURL = url
            }

            try? FileDatePreservation.copyDates(from: url, to: finalURL)

            updateJob(at: index) { job in
                job.status = .completed
                job.outputURL = finalURL
                job.outputBytes = outputBytes
            }
            let saved = max(0, originalBytes - outputBytes)
            AppSettings.lifetimeBytesSaved += saved
            lifetimeBytesSaved = AppSettings.lifetimeBytesSaved
        } catch {
            try? FileManager.default.removeItem(at: outputURL)
            updateJob(at: index) { job in
                job.status = .failed
                job.message = error.localizedDescription
            }
        }
    }

    private func runOptimizer(
        inputURL: URL,
        outputURL: URL,
        mediaKind: SupportedMediaKind,
        preset: CompressionPreset
    ) async throws {
        let paths = AppSettings.toolPaths
        switch mediaKind {
        case .image:
            try await ImageOptimizer.optimize(
                inputURL: inputURL,
                outputURL: outputURL,
                preset: preset,
                vipsURL: ToolDependencyManager.resolve(tool: .vips, configuredPath: paths[.vips] ?? "")
            )
        case .video:
            try await VideoOptimizer.optimize(
                inputURL: inputURL,
                outputURL: outputURL,
                preset: preset,
                ffmpegURL: ToolDependencyManager.resolve(tool: .ffmpeg, configuredPath: paths[.ffmpeg] ?? ""),
                maximumCompressionMode: AppSettings.maximumCompressionVideoMode && preset.useMaximumCompressionVideoMode
            )
        case .pdf:
            try await PDFOptimizer.optimize(
                inputURL: inputURL,
                outputURL: outputURL,
                preset: preset,
                ghostscriptURL: ToolDependencyManager.resolve(tool: .ghostscript, configuredPath: paths[.ghostscript] ?? ""),
                qpdfURL: ToolDependencyManager.resolve(tool: .qpdf, configuredPath: paths[.qpdf] ?? "")
            )
        case .gif:
            try await GIFOptimizer.optimize(
                inputURL: inputURL,
                outputURL: outputURL,
                preset: preset,
                gifsicleURL: ToolDependencyManager.resolve(tool: .gifsicle, configuredPath: paths[.gifsicle] ?? "")
            )
        case .unsupported:
            throw OptimizationCoordinatorError.unsupportedFile
        }
    }
}

import SwiftUI

struct JobQueueView: View {
    let jobs: [OptimizationJob]
    let isProcessing: Bool
    let queueProgress: QueueProgress?
    let hasFinishedJobs: Bool
    var onClearFinished: () -> Void
    var onCancel: () -> Void

    var body: some View {
        GlassCard(title: "Recent jobs") {
            Group {
                if jobs.isEmpty {
                    Text("Optimized files will appear here.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        if let queueProgress, isProcessing {
                            batchProgressView(for: queueProgress)
                        }

                        ScrollView {
                            LazyVStack(spacing: 8) {
                                ForEach(jobs) { job in
                                    JobRowView(job: job)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                        Divider()

                        toolbar
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func batchProgressView(for progress: QueueProgress) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ProgressView(value: progressValue(for: progress))
            Text(progressLabel(for: progress))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var toolbar: some View {
        HStack {
            if isProcessing, queueProgress == nil {
                ProgressView()
                    .controlSize(.small)
                Text("Processing…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Clear finished", action: onClearFinished)
                .disabled(!hasFinishedJobs)
            Button("Cancel", role: .destructive, action: onCancel)
                .disabled(!isProcessing && !jobs.contains(where: { $0.status == .pending }))
        }
    }

    private func progressValue(for progress: QueueProgress) -> Double {
        guard progress.total > 0 else { return 0 }
        let activeStep = min(Double(progress.completed) + 0.25, Double(progress.total))
        return activeStep / Double(progress.total)
    }

    private func progressLabel(for progress: QueueProgress) -> String {
        let current = min(progress.completed + 1, progress.total)
        return "Optimizing \(progress.activeFilename) (\(current) of \(progress.total))"
    }
}

private struct JobRowView: View {
    let job: OptimizationJob

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: iconName)
                .foregroundStyle(iconColor)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 4) {
                Text(job.filename)
                    .font(.system(size: 14, weight: .medium))
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                if job.status == .running {
                    ProgressView()
                        .controlSize(.small)
                }
            }

            Spacer(minLength: 8)

            if job.bytesSaved > 0 {
                Text("−\(ByteCountFormatting.string(for: job.bytesSaved))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.green)
            }
        }
        .padding(.vertical, 4)
    }

    private var iconName: String {
        switch job.status {
        case .pending: return "clock"
        case .running: return "arrow.triangle.2.circlepath"
        case .completed: return "checkmark.circle.fill"
        case .skipped: return "minus.circle"
        case .failed: return "xmark.circle.fill"
        }
    }

    private var iconColor: Color {
        switch job.status {
        case .completed: return .green
        case .failed: return .red
        case .skipped: return .secondary
        case .running: return .accentColor
        case .pending: return .secondary
        }
    }

    private var subtitle: String {
        switch job.status {
        case .pending: return "Queued"
        case .running: return "Optimizing…"
        case .completed:
            if let outputURL = job.outputURL {
                return "Saved to \(outputURL.lastPathComponent)"
            }
            return "Done"
        case .skipped:
            return job.message ?? "Already optimal"
        case .failed:
            return job.message ?? "Failed"
        }
    }
}

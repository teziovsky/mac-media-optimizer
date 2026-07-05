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
                                        .transition(.asymmetric(
                                            insertion: .move(edge: .top).combined(with: .opacity),
                                            removal: .opacity
                                        ))
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .animation(.spring(response: 0.35, dampingFraction: 0.82), value: jobs.map(\.id))
                            .animation(.spring(response: 0.35, dampingFraction: 0.82), value: jobs.map(\.status))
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
                .animation(.easeInOut(duration: 0.3), value: progress.completed)
            Text(progressLabel(for: progress))
                .font(.caption)
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
                .animation(.easeInOut(duration: 0.25), value: progress.completed)
        }
        .transition(.opacity.combined(with: .move(edge: .top)))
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
                .pillActionButton()
                .disabled(!hasFinishedJobs)
            Button("Cancel", role: .destructive, action: onCancel)
                .pillActionButton()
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
                .contentTransition(.symbolEffect(.replace))
                .animation(.spring(response: 0.3, dampingFraction: 0.75), value: job.status)

            VStack(alignment: .leading, spacing: 4) {
                Text(job.filename)
                    .font(.system(size: 14, weight: .medium))
                    .truncatedHoverTooltip(job.filename)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .truncatedHoverTooltip(subtitle, lineLimit: 2)
                if job.status == .running {
                    ProgressView()
                        .controlSize(.small)
                }
            }

            Spacer(minLength: 8)

            if job.status == .failed, let message = job.message, !message.isEmpty {
                Button {
                    PasteboardUtility.copy(message)
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
                .help("Copy error message")
            }

            if job.bytesSaved > 0 {
                Text("−\(ByteCountFormatting.string(for: job.bytesSaved))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.green)
                    .transition(.scale.combined(with: .opacity))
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

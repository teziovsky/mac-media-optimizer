import AppKit
import SwiftUI

private typealias TileLayout = ShelfTileLayout

struct FloatingJobTile: View {
    let job: OptimizationJob
    let onStop: () -> Void
    let onDismiss: () -> Void
    let onDragCopied: () -> Void
    let onHoverChanged: (Bool) -> Void

    @State private var isDragging = false
    @State private var isHovering = false
    @State private var didCopy = false
    @State private var isQuickLookVisible = false
    @State private var copyDismissTask: Task<Void, Never>?

    private var isActive: Bool {
        job.status == .pending || job.status == .running
    }

    private var controlInset: CGFloat {
        isActive ? TileLayout.runningControlInset : TileLayout.completedControlInset
    }

    var body: some View {
        ZStack {
            ShelfPreviewBackground(
                url: previewURL,
                mediaKind: job.mediaKind,
                width: TileLayout.width,
                height: TileLayout.height
            )

            if let shareURL = shareableURL {
                ShelfFileDragSource(
                    url: shareURL,
                    mediaKind: job.mediaKind,
                    onDragBegan: {
                        isDragging = true
                    },
                    onDragEnded: {
                        isDragging = false
                    },
                    onDragCopied: onDragCopied
                )
            }

            if isHovering, !isActive, let previewURL = previewURL {
                hoverOverlay(previewURL: previewURL)
            }

            tileChrome
                .allowsHitTesting(false)

            topControls
        }
        .frame(width: TileLayout.width, height: TileLayout.height)
        .clipShape(RoundedRectangle(cornerRadius: TileLayout.cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: TileLayout.cornerRadius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.28), radius: 16, y: 8)
        .opacity(isDragging ? 0.35 : 1)
        .onHover { hovering in
            guard hovering != isHovering else { return }
            isHovering = hovering
            onHoverChanged(hovering)
        }
        .onDisappear {
            copyDismissTask?.cancel()
            if isQuickLookVisible, let previewURL {
                QuickLookPreview.close(url: previewURL)
            }
        }
    }

    private var mediaBadge: some View {
        Image(systemName: mediaBadgeIcon)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.primary.opacity(0.85))
            .frame(width: 28, height: 28)
            .background(
                .ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
            }
    }

    private var topControls: some View {
        ZStack {
            mediaBadge
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(controlInset)

            expiryCountdown
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.top, controlInset)
                .allowsHitTesting(false)

            topRightControl
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(controlInset)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var topRightControl: some View {
        if isActive {
            Button(action: onStop) {
                Image(systemName: "stop.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.black.opacity(0.85))
                    .frame(width: 28, height: 28)
                    .background(Color(white: 0.92), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Stop optimization")
            .help("Stop optimization")
        } else {
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.black.opacity(0.85))
                    .frame(width: 28, height: 28)
                    .background(Color(white: 0.92), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss")
            .help("Dismiss")
        }
    }

    private var tileChrome: some View {
        VStack {
            Spacer()
            bottomInfoOverlay
        }
    }

    @ViewBuilder
    private var expiryCountdown: some View {
        if hasExpiryCountdown {
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                if let remaining = expiryRemainingSeconds, remaining > 0 {
                    Text("\(remaining)s")
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.black.opacity(0.85))
                        .padding(.horizontal, 7)
                        .frame(height: 24)
                        .background(Color(white: 0.92), in: Capsule())
                        .accessibilityLabel("Closes in \(remaining) seconds")
                }
            }
        }
    }

    @ViewBuilder
    private var bottomInfoOverlay: some View {
        VStack(spacing: 4) {
            if isActive {
                Text(statusLabel)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                ProgressView()
                    .controlSize(.small)
                    .tint(.white.opacity(0.85))
            } else if job.status == .completed || job.status == .skipped {
                sizeComparison
                if let dimensions = job.displayDimensions {
                    Text(dimensions.displayString)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.92))
                }
            } else if job.status == .failed {
                Text(job.message ?? "Failed")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.92))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background {
            LinearGradient(
                colors: [.clear, .black.opacity(0.55), .black.opacity(0.78)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    @ViewBuilder
    private var sizeComparison: some View {
        HStack(spacing: 6) {
            Text(ByteCountFormatting.compactString(for: job.originalBytes))
                .foregroundStyle(Color(red: 0.98, green: 0.45, blue: 0.36))
            Text("→")
                .foregroundStyle(.white.opacity(0.85))
            if let outputBytes = job.outputBytes {
                Text(ByteCountFormatting.compactString(for: outputBytes))
                    .foregroundStyle(Color(red: 0.38, green: 0.72, blue: 1.0))
            }
        }
        .font(.system(size: 13, weight: .semibold))
    }

    private func hoverOverlay(previewURL: URL) -> some View {
        ZStack {
            Color.black.opacity(0.42)
                .allowsHitTesting(false)

            HStack(spacing: 10) {
                Button {
                    copyToClipboard(previewURL: previewURL)
                } label: {
                    Image(systemName: didCopy ? "checkmark" : "doc.on.clipboard")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(didCopy ? .green : .primary)
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)
                .background(.ultraThinMaterial, in: Capsule())
                .accessibilityLabel("Copy to Clipboard")
                .help(didCopy ? "Copied" : "Copy to Clipboard")

                Button {
                    isQuickLookVisible = QuickLookPreview.toggle(url: previewURL)
                } label: {
                    Image(systemName: isQuickLookVisible ? "eye.slash" : "eye")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)
                .background(.ultraThinMaterial, in: Capsule())
                .accessibilityLabel(isQuickLookVisible ? "Close Quick Look" : "Quick Look")
                .help(isQuickLookVisible ? "Close Quick Look" : "Quick Look")
            }
        }
    }

    private func copyToClipboard(previewURL: URL) {
        PasteboardUtility.copyFile(shareableURL ?? previewURL)
        didCopy = true
        copyDismissTask?.cancel()
        copyDismissTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            onDismiss()
        }
    }
}

extension FloatingJobTile {
    private var previewURL: URL? {
        switch job.status {
        case .completed:
            return job.outputURL
        case .skipped:
            return job.inputURL
        default:
            return job.inputURL
        }
    }

    private var shareableURL: URL? {
        switch job.status {
        case .completed:
            return job.outputURL
        case .skipped:
            return job.inputURL
        default:
            return nil
        }
    }

    private var expiryRemainingSeconds: Int? {
        if let pausedExpiryRemaining = job.pausedExpiryRemaining {
            return max(0, Int(ceil(pausedExpiryRemaining)))
        }
        guard let expiresAt = job.expiresAt else { return nil }
        return max(0, Int(ceil(expiresAt.timeIntervalSinceNow)))
    }

    private var hasExpiryCountdown: Bool {
        job.expiresAt != nil || job.pausedExpiryRemaining != nil
    }

    private var statusLabel: String {
        switch job.status {
        case .pending: return "Queued"
        case .running: return "Optimizing"
        default: return ""
        }
    }

    private var mediaBadgeIcon: String {
        switch job.mediaKind {
        case .image: return "photo"
        case .video: return "video"
        case .pdf: return "doc.richtext"
        case .gif: return "photo.stack"
        case .unsupported: return "questionmark"
        }
    }
}

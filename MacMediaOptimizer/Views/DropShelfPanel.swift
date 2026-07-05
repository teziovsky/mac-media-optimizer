import AppKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class DropShelfPanelController: ObservableObject {
    @Published private(set) var isVisible = false
    private(set) var isAutoShown = false

    private var panel: NSPanel?
    private weak var appState: AppState?
    private var hostingView: NSHostingView<AnyView>?
    private var pendingContentSize: NSSize?
    private var contentSizeUpdateTask: Task<Void, Never>?
    private var orderOutTask: Task<Void, Never>?
    private var raiseTask: Task<Void, Never>?

    func configure(appState: AppState) {
        self.appState = appState
    }

    func toggleManual() {
        if isVisible, !isAutoShown {
            hide()
        } else {
            show(autoShown: false)
        }
    }

    func show(autoShown: Bool) {
        orderOutTask?.cancel()
        orderOutTask = nil
        if panel == nil {
            panel = makePanel()
        }
        positionPanel()
        raisePanel()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.82)) {
            isVisible = true
        }
        isAutoShown = autoShown
    }

    func hide() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            isVisible = false
        }
        isAutoShown = false
        scheduleOrderOut()
    }

    func repositionIfVisible() {
        guard isVisible else { return }
        positionPanel()
        raisePanel()
    }

    func raiseIfVisible() {
        guard isVisible else { return }
        scheduleRaisePanel()
    }

    func updateContentSize(_ size: CGSize) {
        guard let panel else { return }
        let padding: CGFloat = 16
        let newSize = NSSize(
            width: min(max(size.width + padding, 220), 300),
            height: min(max(size.height + padding, 120), 560)
        )
        let currentSize = panel.contentRect(forFrameRect: panel.frame).size
        guard !currentSize.isApproximatelyEqual(to: newSize)
            || pendingContentSize != nil else { return }

        pendingContentSize = newSize
        scheduleContentSizeUpdate()
    }

    private func raisePanel() {
        panel?.orderFrontRegardless()
    }

    private func scheduleRaisePanel() {
        guard raiseTask == nil else { return }
        raiseTask = Task { @MainActor [weak self] in
            await Task.yield()
            try? await Task.sleep(for: .milliseconds(1))
            guard let self else { return }
            self.raiseTask = nil
            guard self.isVisible else { return }
            self.raisePanel()
        }
    }

    private func scheduleOrderOut() {
        orderOutTask?.cancel()
        orderOutTask = Task { @MainActor [weak self] in
            await Task.yield()
            try? await Task.sleep(for: .milliseconds(1))
            guard let self, !Task.isCancelled else { return }
            self.orderOutTask = nil
            guard !self.isVisible else { return }
            self.panel?.orderOut(nil)
        }
    }

    private func scheduleContentSizeUpdate() {
        guard contentSizeUpdateTask == nil else { return }
        contentSizeUpdateTask = Task { @MainActor [weak self] in
            await Task.yield()
            try? await Task.sleep(for: .milliseconds(1))
            guard let self, !Task.isCancelled else { return }
            self.contentSizeUpdateTask = nil
            self.applyPendingContentSize()
        }
    }

    private func applyPendingContentSize() {
        guard let panel, let newSize = pendingContentSize else { return }
        pendingContentSize = nil

        let currentSize = panel.contentRect(forFrameRect: panel.frame).size
        guard !currentSize.isApproximatelyEqual(to: newSize) else {
            positionPanel()
            return
        }

        panel.setFrame(panelFrame(forContentSize: newSize), display: false)
        scheduleRaisePanel()
    }

    private func targetScreen() -> NSScreen? {
        let mouseLocation = NSEvent.mouseLocation
        if let screen = NSScreen.screens.first(where: { NSMouseInRect(mouseLocation, $0.frame, false) }) {
            return screen
        }
        return NSScreen.main ?? NSScreen.screens.first
    }

    private func positionPanel() {
        guard let panel else { return }
        guard let screen = targetScreen() else { return }

        panel.setFrameOrigin(panelOrigin(forPanelSize: panel.frame.size, on: screen))
    }

    private func panelFrame(forContentSize contentSize: NSSize) -> NSRect {
        guard let panel else { return NSRect(origin: .zero, size: contentSize) }
        let frameSize = panel.frameRect(forContentRect: NSRect(origin: .zero, size: contentSize)).size
        let screen = targetScreen()
        let origin = screen.map { panelOrigin(forPanelSize: frameSize, on: $0) } ?? panel.frame.origin
        return NSRect(origin: origin, size: frameSize)
    }

    private func panelOrigin(forPanelSize panelSize: NSSize, on screen: NSScreen) -> NSPoint {
        let margin: CGFloat = 24
        let visibleFrame = screen.visibleFrame
        var origin = NSPoint.zero

        switch AppSettings.shelfScreenCorner {
        case .bottomRight:
            origin.x = visibleFrame.maxX - panelSize.width - margin
            origin.y = visibleFrame.minY + margin
        case .bottomLeft:
            origin.x = visibleFrame.minX + margin
            origin.y = visibleFrame.minY + margin
        case .topRight:
            origin.x = visibleFrame.maxX - panelSize.width - margin
            origin.y = visibleFrame.maxY - panelSize.height - margin
        case .topLeft:
            origin.x = visibleFrame.minX + margin
            origin.y = visibleFrame.maxY - panelSize.height - margin
        }

        origin.x = max(visibleFrame.minX + margin, min(origin.x, visibleFrame.maxX - panelSize.width - margin))
        origin.y = max(visibleFrame.minY + margin, min(origin.y, visibleFrame.maxY - panelSize.height - margin))

        return origin
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 260, height: 120),
            styleMask: [.nonactivatingPanel, .fullSizeContentView, .hudWindow],
            backing: .buffered,
            defer: false
        )
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isFloatingPanel = true
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = false
        panel.backgroundColor = .clear
        panel.hasShadow = true

        if let appState {
            let rootView = DropShelfContentView(onSizeChange: { [weak self] size in
                self?.updateContentSize(size)
            })
            .environmentObject(appState)

            let hosting = NSHostingView(rootView: AnyView(rootView))
            hosting.autoresizingMask = [.width, .height]
            panel.contentView = hosting
            hostingView = hosting
        }

        return panel
    }
}

private extension NSSize {
    func isApproximatelyEqual(to other: NSSize, tolerance: CGFloat = 0.5) -> Bool {
        abs(width - other.width) <= tolerance
            && abs(height - other.height) <= tolerance
    }
}

private struct DropShelfContentView: View {
    @EnvironmentObject private var appState: AppState
    @State private var isTargeted = false
    @State private var toastMessage: String?
    @State private var toastTask: Task<Void, Never>?
    var onSizeChange: (CGSize) -> Void

    var body: some View {
        ZStack(alignment: .top) {
            shelfContent

            if let toastMessage {
                Text(toastMessage)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .liquidGlassCard(cornerRadius: 999, interactive: false)
                    .padding(.top, 4)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(6)
        .background(
            GeometryReader { proxy in
                Color.clear
                    .onAppear { onSizeChange(proxy.size) }
                    .onChange(of: proxy.size) { _, newSize in
                        onSizeChange(newSize)
                    }
            }
        )
        .onChange(of: displayJobs.map(\.id)) { _, _ in
            appState.shelfController.raiseIfVisible()
        }
        .onChange(of: displayJobs.map(\.status)) { _, _ in
            appState.shelfController.raiseIfVisible()
        }
        .onChange(of: appState.coordinator.jobs.isEmpty) { _, isEmpty in
            if isEmpty {
                appState.shelfController.hide()
            }
        }
    }

    @ViewBuilder
    private var shelfContent: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: 6) {
                shelfStack
            }
        } else {
            shelfStack
        }
    }

    private var shelfStack: some View {
        VStack(spacing: 6) {
            dropZone

            if !displayJobs.isEmpty {
                jobCardsSection
                    .animation(.spring(response: 0.35, dampingFraction: 0.82), value: displayJobs.map(\.id))
                    .animation(.spring(response: 0.35, dampingFraction: 0.82), value: displayJobs.map(\.status))
            }
        }
    }

    private var dropZone: some View {
        VStack(spacing: 6) {
            Image(systemName: "tray.and.arrow.down.fill")
                .font(.title3)
                .symbolEffect(.bounce, value: isTargeted)
            Text(AppBranding.shelfHint)
                .font(.subheadline.weight(.semibold))
            Text("PNG · JPEG · MP4 · PDF · GIF")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(12)
        .liquidGlassCard(cornerRadius: 14, interactive: true)
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isTargeted ? Color.accentColor : Color.clear, lineWidth: 2)
        }
        .scaleEffect(isTargeted ? 1.02 : 1)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isTargeted)
        .onDrop(of: AppState.supportedDropTypes, isTargeted: $isTargeted) { providers in
            appState.handleDrop(providers: providers)
            return true
        }
    }

    private var jobCardsSection: some View {
        ForEach(Array(displayJobs.enumerated()), id: \.element.id) { index, job in
            ShelfJobCard(
                job: job,
                index: index,
                onDismiss: { appState.coordinator.removeJob(id: job.id) },
                onCopied: { showToast("Copied") },
                onDragCopied: { appState.coordinator.removeJob(id: job.id) },
                onHoverChanged: { hovering in
                    if hovering {
                        appState.coordinator.pauseExpiry(jobID: job.id)
                    } else {
                        appState.coordinator.resumeExpiry(jobID: job.id)
                    }
                }
            )
            .transition(.asymmetric(
                insertion: .move(edge: .top).combined(with: .opacity),
                removal: .move(edge: .top).combined(with: .opacity)
            ))
        }
    }

    private var displayJobs: [OptimizationJob] {
        Array(appState.coordinator.jobs.prefix(12))
    }

    private func showToast(_ message: String) {
        toastTask?.cancel()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            toastMessage = message
        }
        toastTask = Task {
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.2)) {
                    toastMessage = nil
                }
            }
        }
    }
}

private struct ShelfJobCard: View {
    let job: OptimizationJob
    let index: Int
    let onDismiss: () -> Void
    let onCopied: () -> Void
    let onDragCopied: () -> Void
    let onHoverChanged: (Bool) -> Void

    @State private var appeared = false
    @State private var isDragging = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            cardBody
                .overlay {
                    if let shareURL = shareableURL {
                        ShelfFileDragSource(
                            url: shareURL,
                            mediaKind: job.mediaKind,
                            onDragBegan: {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                    isDragging = true
                                }
                            },
                            onDragEnded: {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                                    isDragging = false
                                }
                            },
                            onDragCopied: onDragCopied
                        )
                    }
                }

            HStack(spacing: 0) {
                Spacer(minLength: 0)
                if let shareURL = shareableURL {
                    Button {
                        copyToPasteboard(shareURL)
                        onCopied()
                    } label: {
                        Image(systemName: "doc.on.doc")
                    }
                    .buttonStyle(.plain)
                    .help("Copy file")
                    .font(.caption2)
                    .padding(8)
                }
            }

            Button(action: onDismiss) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 13))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.secondary, Color.primary.opacity(0.08))
            }
            .buttonStyle(.plain)
            .offset(x: 6, y: -6)
            .help("Dismiss")
        }
        .opacity(isDragging ? 0.35 : (appeared ? 1 : 0))
        .scaleEffect(isDragging ? 0.94 : (appeared ? 1 : 0.96))
        .offset(y: appeared ? 0 : -8)
        .onAppear {
            let delay = Double(min(index, 8)) * 0.04
            withAnimation(.spring(response: 0.35, dampingFraction: 0.82).delay(delay)) {
                appeared = true
            }
        }
        .onHover { hovering in
            onHoverChanged(hovering)
        }
    }

    private var cardBody: some View {
        HStack(spacing: 8) {
            thumbnail
                .frame(width: 28, height: 28)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

            VStack(alignment: .leading, spacing: 1) {
                Text(job.filename)
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)
                HStack(spacing: 4) {
                    Text(statusText)
                        .lineLimit(1)
                    expiryCountdown
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 2)

            if job.status == .running {
                ProgressView()
                    .controlSize(.mini)
            } else if job.bytesSaved > 0 {
                Text("−\(ByteCountFormatting.string(for: job.bytesSaved))")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.green)
            }

            if shareableURL != nil {
                Color.clear
                    .frame(width: 20, height: 20)
            }
        }
        .padding(8)
        .liquidGlassCard(cornerRadius: 10, interactive: true)
        .overlay {
            expiryRing
        }
    }

    @ViewBuilder
    private var expiryCountdown: some View {
        if hasExpiryCountdown {
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                if let remaining = expiryRemainingSeconds, remaining > 0 {
                    Text("\(remaining)s")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }

    private var expiryRemainingSeconds: Int? {
        if let pausedExpiryRemaining = job.pausedExpiryRemaining {
            return max(0, Int(ceil(pausedExpiryRemaining)))
        }
        guard let expiresAt = job.expiresAt else { return nil }
        let remaining = Int(ceil(expiresAt.timeIntervalSinceNow))
        return max(0, remaining)
    }

    @ViewBuilder
    private var expiryRing: some View {
        if hasExpiryCountdown {
            TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                if let progress = expiryProgress {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.12 * (1 - progress)), lineWidth: 1)
                }
            }
        }
    }

    private var expiryProgress: Double? {
        let total = TimeInterval(AppSettings.shelfAutoDismissSeconds)
        guard total > 0 else { return nil }
        if let pausedExpiryRemaining = job.pausedExpiryRemaining {
            return max(0, min(pausedExpiryRemaining / total, 1))
        }
        guard let expiresAt = job.expiresAt else { return nil }
        let remaining = expiresAt.timeIntervalSinceNow
        guard remaining > 0 else { return 0 }
        return remaining / total
    }

    private var hasExpiryCountdown: Bool {
        job.expiresAt != nil || job.pausedExpiryRemaining != nil
    }

    @ViewBuilder
    private var thumbnail: some View {
        if let shareURL = shareableURL,
           job.mediaKind == .image,
           let image = NSImage(contentsOf: shareURL) {
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
        } else {
            Image(systemName: mediaIcon)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.primary.opacity(0.06))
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

    private var mediaIcon: String {
        switch job.mediaKind {
        case .image: return "photo"
        case .video: return "film"
        case .pdf: return "doc.richtext"
        case .gif: return "photo.stack"
        case .unsupported: return "questionmark"
        }
    }

    private var statusText: String {
        switch job.status {
        case .pending: return "Queued"
        case .running: return "Optimizing…"
        case .completed: return "Ready — drag to share"
        case .skipped: return job.message ?? "Already optimal"
        case .failed: return job.message ?? "Failed"
        }
    }

    private func copyToPasteboard(_ url: URL) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([url as NSURL])
    }
}

private struct ShelfFileDragSource: NSViewRepresentable {
    let url: URL
    let mediaKind: SupportedMediaKind
    let onDragBegan: () -> Void
    let onDragEnded: () -> Void
    let onDragCopied: () -> Void

    func makeNSView(context: Context) -> ShelfFileDragView {
        ShelfFileDragView(
            url: url,
            mediaKind: mediaKind,
            onDragBegan: onDragBegan,
            onDragEnded: onDragEnded,
            onDragCopied: onDragCopied
        )
    }

    func updateNSView(_ nsView: ShelfFileDragView, context: Context) {
        nsView.url = url
        nsView.mediaKind = mediaKind
        nsView.onDragBegan = onDragBegan
        nsView.onDragEnded = onDragEnded
        nsView.onDragCopied = onDragCopied
    }
}

private final class ShelfFilePasteboardWriter: NSObject, NSPasteboardWriting {
    private let fileURL: URL
    private let mediaKind: SupportedMediaKind

    init(fileURL: URL, mediaKind: SupportedMediaKind) {
        self.fileURL = fileURL
        self.mediaKind = mediaKind
    }

    func writableTypes(for pasteboard: NSPasteboard) -> [NSPasteboard.PasteboardType] {
        var types: [NSPasteboard.PasteboardType] = [
            .fileURL,
            NSPasteboard.PasteboardType("NSFilenamesPboardType"),
            .URL
        ]

        switch mediaKind {
        case .image, .gif:
            types.append(contentsOf: [.tiff, .png, NSPasteboard.PasteboardType(UTType.image.identifier)])
        case .video:
            types.append(NSPasteboard.PasteboardType(UTType.movie.identifier))
        case .pdf:
            types.append(NSPasteboard.PasteboardType(UTType.pdf.identifier))
        case .unsupported:
            break
        }

        return types
    }

    func pasteboardPropertyList(forType type: NSPasteboard.PasteboardType) -> Any? {
        switch type {
        case .fileURL:
            return fileURL.absoluteString.data(using: .utf8)
        case NSPasteboard.PasteboardType("NSFilenamesPboardType"):
            return [fileURL.path]
        case .URL:
            return fileURL.absoluteString
        case .tiff:
            guard mediaKind == .image || mediaKind == .gif,
                  let image = NSImage(contentsOf: fileURL),
                  let data = image.tiffRepresentation else {
                return nil
            }
            return data
        case .png:
            guard mediaKind == .image || mediaKind == .gif else { return nil }
            return try? Data(contentsOf: fileURL)
        default:
            if type.rawValue == UTType.image.identifier,
               mediaKind == .image || mediaKind == .gif,
               let image = NSImage(contentsOf: fileURL),
               let data = image.tiffRepresentation {
                return data
            }
            if type.rawValue == UTType.movie.identifier {
                return fileURL.absoluteString.data(using: .utf8)
            }
            if type.rawValue == UTType.pdf.identifier {
                return try? Data(contentsOf: fileURL)
            }
            return nil
        }
    }
}

private final class ShelfFileDragView: NSView, NSDraggingSource {
    var url: URL
    var mediaKind: SupportedMediaKind
    var onDragBegan: () -> Void
    var onDragEnded: () -> Void
    var onDragCopied: () -> Void
    private var dragThresholdMet = false

    init(
        url: URL,
        mediaKind: SupportedMediaKind,
        onDragBegan: @escaping () -> Void,
        onDragEnded: @escaping () -> Void,
        onDragCopied: @escaping () -> Void
    ) {
        self.url = url
        self.mediaKind = mediaKind
        self.onDragBegan = onDragBegan
        self.onDragEnded = onDragEnded
        self.onDragCopied = onDragCopied
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        dragThresholdMet = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard !dragThresholdMet else { return }
        dragThresholdMet = true
        onDragBegan()

        let pasteboardItem = ShelfFilePasteboardWriter(fileURL: url, mediaKind: mediaKind)
        let draggingItem = NSDraggingItem(pasteboardWriter: pasteboardItem)
        draggingItem.setDraggingFrame(bounds, contents: dragPreviewImage())

        beginDraggingSession(with: [draggingItem], event: event, source: self)
    }

    private func dragPreviewImage() -> NSImage? {
        switch mediaKind {
        case .image, .gif:
            return NSImage(contentsOf: url)
        default:
            return NSWorkspace.shared.icon(forFile: url.path)
        }
    }

    func draggingSession(
        _ session: NSDraggingSession,
        sourceOperationMaskFor context: NSDraggingContext
    ) -> NSDragOperation {
        .copy
    }

    func draggingSession(
        _ session: NSDraggingSession,
        endedAt screenPoint: NSPoint,
        operation: NSDragOperation
    ) {
        defer { onDragEnded() }

        if operation.contains(.copy) || operation.contains(.move) || operation.contains(.link) {
            onDragCopied()
        }
    }
}

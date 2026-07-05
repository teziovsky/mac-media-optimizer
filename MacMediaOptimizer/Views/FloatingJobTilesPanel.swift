import AppKit
import SwiftUI

@MainActor
final class FloatingJobTilesPanelController: ObservableObject {
    @Published private(set) var isVisible = false
    @Published private(set) var availableContentHeight: CGFloat = ShelfTileLayout.height
    @Published private(set) var listVerticalOrigin: FloatingJobTilesListVerticalOrigin = .top

    private var panel: NSPanel?
    private weak var appState: AppState?
    private var pendingContentSize: NSSize?
    private var contentSizeUpdateTask: Task<Void, Never>?
    private var orderOutTask: Task<Void, Never>?
    private var raiseTask: Task<Void, Never>?

    func configure(appState: AppState) {
        self.appState = appState
    }

    func syncVisibility(hasJobs: Bool) {
        if hasJobs {
            show()
        } else {
            hide()
        }
    }

    func show() {
        orderOutTask?.cancel()
        orderOutTask = nil
        refreshAvailableContentHeight()
        if panel == nil {
            panel = makePanel()
        }
        positionPanel()
        raisePanel()
        isVisible = true
    }

    func hide() {
        isVisible = false
        scheduleOrderOut()
    }

    func repositionIfVisible() {
        guard isVisible else { return }
        refreshAvailableContentHeight()
        positionPanel()
        raisePanel()
    }

    func raiseIfVisible() {
        guard isVisible else { return }
        scheduleRaisePanel()
    }

    func updateContentSize(_ size: CGSize) {
        guard let panel else { return }
        refreshAvailableContentHeight()
        let maxHeight = targetScreen().map(maxPanelHeight(on:)) ?? 900
        let newSize = NSSize(
            width: min(
                max(
                    size.width + FloatingJobTilesPanelLayout.panelPadding,
                    ShelfTileLayout.width + FloatingJobTilesPanelLayout.panelPadding),
                320
            ),
            height: min(
                max(
                    size.height + FloatingJobTilesPanelLayout.panelPadding,
                    ShelfTileLayout.height + FloatingJobTilesPanelLayout.panelPadding),
                maxHeight
            )
        )
        let currentSize = panel.contentRect(forFrameRect: panel.frame).size
        guard
            !currentSize.isApproximatelyEqual(to: newSize)
                || pendingContentSize != nil
        else { return }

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
        if isVisible, let panelScreen = panel?.screen {
            return panelScreen
        }

        let mouseLocation = NSEvent.mouseLocation
        if let screen = NSScreen.screens.first(where: {
            NSMouseInRect(mouseLocation, $0.frame, false)
        }) {
            return screen
        }
        return NSScreen.main ?? NSScreen.screens.first
    }

    private func refreshAvailableContentHeight() {
        let maxHeight = targetScreen().map(maxPanelHeight(on:)) ?? 900
        let contentHeight = max(
            ShelfTileLayout.height,
            maxHeight - FloatingJobTilesPanelLayout.contentHeightAdjustment
        )
        if abs(availableContentHeight - contentHeight) > 0.5 {
            availableContentHeight = contentHeight
        }

        let nextOrigin = Self.listVerticalOrigin(for: tileScreenCorner)
        if listVerticalOrigin != nextOrigin {
            listVerticalOrigin = nextOrigin
        }
    }

    private func positionPanel() {
        guard let panel else { return }
        guard let screen = targetScreen() else { return }
        panel.setFrameOrigin(panelOrigin(forPanelSize: panel.frame.size, on: screen))
    }

    private func panelFrame(forContentSize contentSize: NSSize) -> NSRect {
        guard let panel else { return NSRect(origin: .zero, size: contentSize) }
        let frameSize = panel.frameRect(forContentRect: NSRect(origin: .zero, size: contentSize))
            .size
        let screen = targetScreen()
        let origin =
            screen.map { panelOrigin(forPanelSize: frameSize, on: $0) } ?? panel.frame.origin
        return NSRect(origin: origin, size: frameSize)
    }

    private func panelOrigin(forPanelSize panelSize: NSSize, on screen: NSScreen) -> NSPoint {
        let margin: CGFloat = 24
        let visibleFrame = screen.visibleFrame
        var origin = NSPoint.zero

        switch tileScreenCorner {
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

        origin.x = max(
            visibleFrame.minX + margin, min(origin.x, visibleFrame.maxX - panelSize.width - margin))
        origin.y = max(
            visibleFrame.minY + margin, min(origin.y, visibleFrame.maxY - panelSize.height - margin)
        )

        return origin
    }

    private var tileScreenCorner: ShelfScreenCorner {
        switch AppSettings.shelfScreenCorner {
        case .bottomRight:
            return .topRight
        case .bottomLeft:
            return .topLeft
        case .topRight:
            return .bottomRight
        case .topLeft:
            return .bottomLeft
        }
    }

    private static func listVerticalOrigin(
        for tileScreenCorner: ShelfScreenCorner
    ) -> FloatingJobTilesListVerticalOrigin {
        switch tileScreenCorner {
        case .bottomLeft, .bottomRight:
            return .bottom
        case .topLeft, .topRight:
            return .top
        }
    }

    private func maxPanelHeight(on screen: NSScreen) -> CGFloat {
        let shelfHeight = ShelfTileLayout.shelfContentSize(
            for: AppSettings.shelfProcessSlots.count
        ).height
        return Self.maxPanelHeight(
            visibleFrameHeight: screen.visibleFrame.height,
            shelfHeight: shelfHeight,
            margin: FloatingJobTilesPanelLayout.margin
        )
    }

    nonisolated static func maxPanelHeight(
        visibleFrameHeight: CGFloat,
        shelfHeight: CGFloat,
        margin: CGFloat
    ) -> CGFloat {
        let shelfReservation = shelfHeight + margin
        return max(
            ShelfTileLayout.height + margin,
            visibleFrameHeight - shelfReservation - margin
        )
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(
                x: 0, y: 0, width: ShelfTileLayout.width, height: ShelfTileLayout.height),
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
        panel.hasShadow = false

        if let appState {
            let rootView = FloatingJobTilesContentView(onSizeChange: { [weak self] size in
                self?.updateContentSize(size)
            })
            .environmentObject(appState)

            let hosting = NSHostingView(rootView: AnyView(rootView))
            hosting.autoresizingMask = [.width, .height]
            panel.contentView = hosting
        }

        return panel
    }
}

private enum FloatingJobTilesPanelLayout {
    static let contentPadding: CGFloat = 4
    static let panelPadding: CGFloat = 12
    static let margin: CGFloat = 24

    static var contentHeightAdjustment: CGFloat {
        panelPadding + contentPadding * 2
    }
}

enum FloatingJobTilesListVerticalOrigin: Equatable {
    case top
    case bottom
}

struct FloatingJobTilesLayout: Equatable {
    let visibleJobs: [OptimizationJob]
    let hiddenJobs: [OptimizationJob]
    let maxSlots: Int

    var stackCount: Int {
        hiddenJobs.count
    }

    var renderedSlotCount: Int {
        visibleJobs.count + (hiddenJobs.isEmpty ? 0 : 1)
    }

    init(
        jobs: [OptimizationJob],
        availableHeight: CGFloat,
        tileHeight: CGFloat = ShelfTileLayout.height,
        spacing: CGFloat = ShelfTileLayout.spacing
    ) {
        maxSlots = Self.slotCapacity(
            availableHeight: availableHeight,
            tileHeight: tileHeight,
            spacing: spacing
        )

        guard jobs.count > maxSlots else {
            visibleJobs = jobs
            hiddenJobs = []
            return
        }

        let visibleCount = max(1, maxSlots - 1)
        visibleJobs = Array(jobs.prefix(visibleCount))
        hiddenJobs = Array(jobs.dropFirst(visibleCount))
    }

    static func slotCapacity(
        availableHeight: CGFloat,
        tileHeight: CGFloat = ShelfTileLayout.height,
        spacing: CGFloat = ShelfTileLayout.spacing
    ) -> Int {
        guard availableHeight.isFinite, availableHeight > 0 else { return 1 }
        let stride = tileHeight + spacing
        guard stride > 0 else { return 1 }
        return max(1, Int(floor((availableHeight + spacing) / stride)))
    }

    func offset(
        forSlotAt slotIndex: Int,
        verticalOrigin: FloatingJobTilesListVerticalOrigin,
        tileHeight: CGFloat = ShelfTileLayout.height,
        spacing: CGFloat = ShelfTileLayout.spacing
    ) -> CGFloat {
        let clampedIndex = max(0, min(slotIndex, max(0, renderedSlotCount - 1)))
        let visualIndex: Int
        switch verticalOrigin {
        case .top:
            visualIndex = clampedIndex
        case .bottom:
            visualIndex = max(0, renderedSlotCount - clampedIndex - 1)
        }
        return CGFloat(visualIndex) * (tileHeight + spacing)
    }
}

private struct FloatingJobTilesContentView: View {
    @EnvironmentObject private var appState: AppState
    var onSizeChange: (CGSize) -> Void

    private var layout: FloatingJobTilesLayout {
        FloatingJobTilesLayout(
            jobs: appState.coordinator.jobs,
            availableHeight: appState.jobTilesController.availableContentHeight
        )
    }

    private var stackedJobIDs: [UUID] {
        layout.hiddenJobs.map(\.id)
    }

    private var listVerticalOrigin: FloatingJobTilesListVerticalOrigin {
        appState.jobTilesController.listVerticalOrigin
    }

    private var contentHeight: CGFloat {
        let slotCount = layout.renderedSlotCount
        guard slotCount > 0 else { return 0 }
        return CGFloat(slotCount) * ShelfTileLayout.height
            + CGFloat(slotCount - 1) * ShelfTileLayout.spacing
    }

    var body: some View {
        ZStack(alignment: .top) {
            ForEach(Array(layout.visibleJobs.enumerated()), id: \.element.id) { index, job in
                FloatingJobTile(
                    job: job,
                    onStop: { appState.coordinator.cancelJob(id: job.id) },
                    onDismiss: { appState.coordinator.removeJob(id: job.id) },
                    onDragCopied: { appState.coordinator.removeJob(id: job.id) },
                    onHoverChanged: { hovering in
                        if hovering {
                            appState.coordinator.pauseExpiry(jobID: job.id)
                        } else {
                            appState.coordinator.resumeExpiry(jobID: job.id)
                        }
                    }
                )
                .offset(y: layout.offset(forSlotAt: index, verticalOrigin: listVerticalOrigin))
                .zIndex(Double(layout.renderedSlotCount - index))
            }

            if layout.stackCount > 0 {
                FloatingJobStackTile(count: layout.stackCount)
                    .offset(
                        y: layout.offset(
                            forSlotAt: layout.visibleJobs.count,
                            verticalOrigin: listVerticalOrigin
                        )
                    )
                    .zIndex(0)
            }
        }
        .frame(width: ShelfTileLayout.width, height: contentHeight, alignment: .top)
        .padding(FloatingJobTilesPanelLayout.contentPadding)
        .background(
            GeometryReader { proxy in
                Color.clear
                    .onAppear { onSizeChange(proxy.size) }
                    .onChange(of: proxy.size) { _, newSize in
                        onSizeChange(newSize)
                    }
            }
        )
        .onAppear {
            appState.coordinator.setStackedJobIDs(stackedJobIDs)
        }
        .onChange(of: stackedJobIDs) { _, newValue in
            appState.coordinator.setStackedJobIDs(newValue)
        }
    }
}

private struct FloatingJobStackTile: View {
    let count: Int

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: ShelfTileLayout.cornerRadius, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: ShelfTileLayout.cornerRadius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                }

            VStack(spacing: 8) {
                Image(systemName: "square.stack.3d.up.fill")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(.primary.opacity(0.78))

                Text("\(count)")
                    .font(.system(size: 34, weight: .bold).monospacedDigit())
                    .foregroundStyle(.primary)

                Text(count == 1 ? "stacked item" : "stacked items")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: ShelfTileLayout.width, height: ShelfTileLayout.height)
        .clipShape(RoundedRectangle(cornerRadius: ShelfTileLayout.cornerRadius, style: .continuous))
        .shadow(color: .black.opacity(0.22), radius: 14, y: 7)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(count) stacked optimization \(count == 1 ? "item" : "items")")
    }
}

extension NSSize {
    fileprivate func isApproximatelyEqual(to other: NSSize, tolerance: CGFloat = 0.5) -> Bool {
        abs(width - other.width) <= tolerance
            && abs(height - other.height) <= tolerance
    }
}

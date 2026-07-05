import AppKit
import SwiftUI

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

    func refreshLayoutIfVisible() {
        guard isVisible else { return }
        refreshRootView()
        updateContentSize(currentShelfContentSize())
    }

    func raiseIfVisible() {
        guard isVisible else { return }
        scheduleRaisePanel()
    }

    func updateContentSize(_ size: CGSize) {
        guard let panel else { return }
        let padding: CGFloat = 12
        let newSize = NSSize(
            width: size.width + padding,
            height: size.height + padding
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

        origin.x = max(
            visibleFrame.minX + margin, min(origin.x, visibleFrame.maxX - panelSize.width - margin))
        origin.y = max(
            visibleFrame.minY + margin, min(origin.y, visibleFrame.maxY - panelSize.height - margin)
        )

        return origin
    }

    private func makePanel() -> NSPanel {
        let initialContentSize = currentShelfContentSize()
        let panel = NSPanel(
            contentRect: NSRect(
                x: 0,
                y: 0,
                width: initialContentSize.width,
                height: initialContentSize.height
            ),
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
            let hosting = NSHostingView(rootView: rootView(appState: appState))
            hosting.autoresizingMask = [.width, .height]
            panel.contentView = hosting
            hostingView = hosting
        }

        return panel
    }

    private func refreshRootView() {
        guard let appState else { return }
        hostingView?.rootView = rootView(appState: appState)
    }

    private func rootView(appState: AppState) -> AnyView {
        let rootView = DropShelfContentView(onSizeChange: { [weak self] size in
            self?.updateContentSize(size)
        })
        .environmentObject(appState)
        return AnyView(rootView)
    }

    private func currentShelfContentSize() -> CGSize {
        let viewSize = ShelfTileLayout.shelfContentSize(for: AppSettings.shelfProcessSlots.count)
        return CGSize(width: viewSize.width + 12, height: viewSize.height + 12)
    }
}

extension NSSize {
    fileprivate func isApproximatelyEqual(to other: NSSize, tolerance: CGFloat = 0.5) -> Bool {
        abs(width - other.width) <= tolerance
            && abs(height - other.height) <= tolerance
    }
}

private struct DropShelfContentView: View {
    @EnvironmentObject private var appState: AppState
    @State private var targetedSlotID: UUID?
    var onSizeChange: (CGSize) -> Void

    private var shelfSlots: [ShelfProcessSlot] {
        AppSettings.shelfProcessSlots
    }

    private var pipelines: [ProcessingPipeline] {
        AppSettings.processingPipelines
    }

    private var contentSize: CGSize {
        ShelfTileLayout.shelfContentSize(for: shelfSlots.count)
    }

    var body: some View {
        dropZones
            .frame(width: contentSize.width, height: contentSize.height)
            .liquidGlassCard(cornerRadius: ShelfTileLayout.cornerRadius, interactive: false)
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
    }

    @ViewBuilder
    private var dropZones: some View {
        let slots = shelfSlots

        Group {
            if slots.count == 4 {
                GeometryReader { geometry in
                    let cellWidth = geometry.size.width / 2
                    let cellHeight = geometry.size.height / 2

                    VStack(spacing: 0) {
                        ForEach(0..<2, id: \.self) { row in
                            if row > 0 {
                                Divider()
                                    .padding(.horizontal, 10)
                            }
                            HStack(spacing: 0) {
                                ForEach(0..<2, id: \.self) { column in
                                    let index = row * 2 + column
                                    if column > 0 {
                                        Divider()
                                            .padding(.vertical, 10)
                                    }
                                    dropZone(for: slots[index], compact: true)
                                        .frame(width: cellWidth, height: cellHeight)
                                }
                            }
                        }
                    }
                }
            } else {
                GeometryReader { geometry in
                    let availableWidth = max(0, geometry.size.width)
                    let totalWeight = max(1, slots.reduce(0) { $0 + $1.weight })

                    HStack(spacing: 0) {
                        ForEach(Array(slots.enumerated()), id: \.element.id) { index, slot in
                            if index > 0 {
                                Divider()
                            }
                            dropZone(for: slot, compact: false)
                                .frame(
                                    width: availableWidth * CGFloat(slot.weight)
                                        / CGFloat(totalWeight)
                                )
                        }
                    }
                }
            }
        }
    }

    private func dropZone(for slot: ShelfProcessSlot, compact: Bool) -> some View {
        let isTargeted = targetedSlotID == slot.id
        let assignmentLabel = slot.assignment.displayName(pipelines: pipelines)

        return VStack(spacing: compact ? 2 : 4) {
            Image(systemName: slotIcon(for: slot))
                .font(compact ? .body : .title3)
                .symbolEffect(.bounce, value: isTargeted)
            Text(slot.label)
                .font(compact ? .caption.weight(.semibold) : .subheadline.weight(.semibold))
                .lineLimit(1)
            Text(assignmentLabel)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(compact ? 1 : 2)
                .multilineTextAlignment(.center)
            if !compact {
                if slot.assignment == .standard {
                    Text("PNG · JPEG · MP4 · PDF · GIF")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                } else {
                    Text("Images only")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(compact ? 6 : 10)
        .background {
            if isTargeted {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.accentColor.opacity(0.12))
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(isTargeted ? Color.accentColor : Color.clear, lineWidth: 2)
                .padding(4)
        }
        .scaleEffect(isTargeted ? 1.01 : 1)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isTargeted)
        .overlay {
            PasteboardDropTarget(
                isTargeted: Binding(
                    get: { targetedSlotID == slot.id },
                    set: { isTargeted in
                        targetedSlotID =
                            isTargeted
                            ? slot.id : (targetedSlotID == slot.id ? nil : targetedSlotID)
                    }
                )
            ) { urls in
                appState.handleDrop(
                    urls: urls,
                    processAssignment: slot.assignment,
                    processLabel: slot.label
                )
            }
        }
    }

    private func slotIcon(for slot: ShelfProcessSlot) -> String {
        switch slot.assignment {
        case .standard:
            return "tray.and.arrow.down.fill"
        case .pipeline:
            return "arrow.triangle.branch"
        }
    }
}

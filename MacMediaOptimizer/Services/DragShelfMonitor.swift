import AppKit
import UniformTypeIdentifiers

@MainActor
final class DragShelfMonitor: ObservableObject {
    private var timer: Timer?
    private var autoHideTask: Task<Void, Never>?
    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?

    private var isLeftMouseDown = false
    private var dragStartLocation: NSPoint?
    private var dragThresholdMet = false
    private var dragPasteboardChangeCountAtMouseDown = 0

    private let dragThreshold: CGFloat = 4

    func start(appState: AppState, shelfController: DropShelfPanelController) {
        stop()
        installMouseMonitors()
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self, weak appState, weak shelfController] _ in
            Task { @MainActor in
                guard let self, let appState, let shelfController else { return }
                self.tick(appState: appState, shelfController: shelfController)
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        autoHideTask?.cancel()
        autoHideTask = nil
        removeMouseMonitors()
        resetDragState()
    }

    private func tick(appState: AppState, shelfController: DropShelfPanelController) {
        let dragActive = isFileDragActive()
        let modifierSatisfied = isModifierSatisfied()
        let shouldShow = dragActive && modifierSatisfied

        if shouldShow {
            autoHideTask?.cancel()
            autoHideTask = nil
            if !shelfController.isVisible {
                shelfController.show(autoShown: true)
            }
        } else if shelfController.isAutoShown {
            scheduleAutoHide(shelfController: shelfController)
        } else {
            autoHideTask?.cancel()
            autoHideTask = nil
        }
    }

    private func scheduleAutoHide(shelfController: DropShelfPanelController) {
        guard autoHideTask == nil else { return }
        autoHideTask = Task { @MainActor [weak self, weak shelfController] in
            try? await Task.sleep(for: .milliseconds(250))
            defer {
                self?.autoHideTask = nil
            }
            guard !Task.isCancelled, let shelfController else { return }
            guard shelfController.isAutoShown else { return }
            shelfController.hide()
        }
    }

    private func installMouseMonitors() {
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseDragged, .leftMouseUp]

        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            Task { @MainActor in
                self?.handleMouseEvent(event)
            }
        }

        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            Task { @MainActor in
                self?.handleMouseEvent(event)
            }
            return event
        }
    }

    private func removeMouseMonitors() {
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
            self.globalMouseMonitor = nil
        }
        if let localMouseMonitor {
            NSEvent.removeMonitor(localMouseMonitor)
            self.localMouseMonitor = nil
        }
    }

    private func handleMouseEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            isLeftMouseDown = true
            dragStartLocation = event.locationInWindow
            dragThresholdMet = false
            dragPasteboardChangeCountAtMouseDown = dragPasteboard.changeCount
        case .leftMouseDragged:
            guard isLeftMouseDown, !dragThresholdMet, let start = dragStartLocation else { return }
            let current = event.locationInWindow
            let dx = current.x - start.x
            let dy = current.y - start.y
            if hypot(dx, dy) >= dragThreshold {
                dragThresholdMet = true
            }
        case .leftMouseUp:
            resetDragState()
        default:
            break
        }
    }

    private func resetDragState() {
        isLeftMouseDown = false
        dragStartLocation = nil
        dragThresholdMet = false
        dragPasteboardChangeCountAtMouseDown = 0
    }

    private var dragPasteboard: NSPasteboard {
        NSPasteboard(name: .drag)
    }

    private func isFileDragActive() -> Bool {
        guard isLeftMouseDown, dragThresholdMet else { return false }
        guard dragPasteboard.changeCount > dragPasteboardChangeCountAtMouseDown else { return false }
        return DragPasteboardValidator.hasSupportedFilePayload(on: dragPasteboard)
    }

    private func isModifierSatisfied() -> Bool {
        let key = AppSettings.shelfModifierKey
        guard key != .none else { return true }
        return key.isPressed(in: NSEvent.modifierFlags)
    }
}

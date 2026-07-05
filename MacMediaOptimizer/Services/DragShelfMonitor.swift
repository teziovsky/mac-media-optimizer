import AppKit
import UniformTypeIdentifiers

@MainActor
final class DragShelfMonitor: ObservableObject {
    private var timer: Timer?
    private var autoHideTask: Task<Void, Never>?

    func start(appState: AppState, shelfController: DropShelfPanelController) {
        stop()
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
        } else if shelfController.isAutoShown, appState.coordinator.jobs.isEmpty {
            scheduleAutoHide(appState: appState, shelfController: shelfController)
        } else {
            autoHideTask?.cancel()
            autoHideTask = nil
        }
    }

    private func scheduleAutoHide(appState: AppState, shelfController: DropShelfPanelController) {
        guard autoHideTask == nil else { return }
        autoHideTask = Task { @MainActor [weak self, weak appState, weak shelfController] in
            try? await Task.sleep(for: .milliseconds(250))
            defer {
                self?.autoHideTask = nil
            }
            guard !Task.isCancelled, let appState, let shelfController else { return }
            guard shelfController.isAutoShown, appState.coordinator.jobs.isEmpty else { return }
            shelfController.hide()
        }
    }

    private func isFileDragActive() -> Bool {
        let pasteboard = NSPasteboard(name: .drag)
        guard let types = pasteboard.types, !types.isEmpty else { return false }

        let fileTypeIdentifiers: Set<String> = [
            NSPasteboard.PasteboardType.fileURL.rawValue,
            "NSFilenamesPboardType",
            UTType.fileURL.identifier,
            UTType.image.identifier,
            UTType.movie.identifier,
            UTType.pdf.identifier,
            UTType.gif.identifier
        ]

        let hasFilePayload = types.contains { fileTypeIdentifiers.contains($0.rawValue) }
        let mouseIsDragging = NSEvent.pressedMouseButtons & (1 << 0) != 0
        return hasFilePayload && mouseIsDragging
    }

    private func isModifierSatisfied() -> Bool {
        guard AppSettings.shelfRequireModifier else { return true }
        let flags = NSEvent.modifierFlags
        return AppSettings.shelfModifierKey.isPressed(in: flags)
    }
}

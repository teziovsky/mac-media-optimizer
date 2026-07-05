import AppKit
import UniformTypeIdentifiers

@MainActor
final class DragShelfMonitor: ObservableObject {
    private var timer: Timer?

    func start(shelfController: DropShelfPanelController) {
        stop()
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self, weak shelfController] _ in
            Task { @MainActor in
                guard let self, let shelfController else { return }
                self.tick(shelfController: shelfController)
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func tick(shelfController: DropShelfPanelController) {
        let dragActive = isFileDragActive()
        let modifierSatisfied = isModifierSatisfied()
        let shouldShow = dragActive && modifierSatisfied

        if shouldShow {
            if !shelfController.isVisible {
                shelfController.show(autoShown: true)
            }
        } else if shelfController.isAutoShown {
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

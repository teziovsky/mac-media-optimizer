import AppKit
import SwiftUI

struct PasteboardDropTarget: NSViewRepresentable {
    @Binding var isTargeted: Bool
    let onDrop: ([URL]) -> Void

    func makeNSView(context: Context) -> PasteboardDropTargetView {
        let view = PasteboardDropTargetView()
        view.onDrop = onDrop
        view.onTargetChanged = { targeted in
            DispatchQueue.main.async {
                isTargeted = targeted
            }
        }
        return view
    }

    func updateNSView(_ nsView: PasteboardDropTargetView, context: Context) {
        nsView.onDrop = onDrop
        nsView.onTargetChanged = { targeted in
            DispatchQueue.main.async {
                isTargeted = targeted
            }
        }
    }
}

final class PasteboardDropTargetView: NSView {
    var onDrop: (([URL]) -> Void)?
    var onTargetChanged: ((Bool) -> Void)?

    private static let draggedTypes: [NSPasteboard.PasteboardType] = [
        .fileURL,
        NSPasteboard.PasteboardType("NSFilenamesPboardType")
    ]

    override var isOpaque: Bool { false }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        registerForDraggedTypes(Self.draggedTypes)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard DragPasteboardValidator.hasSupportedFilePayload(on: sender.draggingPasteboard) else {
            return []
        }
        onTargetChanged?(true)
        return .copy
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        DragPasteboardValidator.hasSupportedFilePayload(on: sender.draggingPasteboard) ? .copy : []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        onTargetChanged?(false)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        onTargetChanged?(false)
        let urls = DragPasteboardValidator.droppedFileURLs(from: sender.draggingPasteboard)
        guard !urls.isEmpty else { return false }
        onDrop?(urls)
        return true
    }
}

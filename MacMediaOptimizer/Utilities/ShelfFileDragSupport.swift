import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ShelfFileDragSource: NSViewRepresentable {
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

final class ShelfFilePasteboardWriter: NSObject, NSPasteboardWriting {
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

final class ShelfFileDragView: NSView, NSDraggingSource {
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
        let preview = dragPreviewImage()
        draggingItem.setDraggingFrame(dragPreviewFrame(for: preview, event: event), contents: preview)

        beginDraggingSession(with: [draggingItem], event: event, source: self)
    }

    private func dragPreviewFrame(for image: NSImage?, event: NSEvent) -> NSRect {
        let previewSize = dragPreviewSize(for: image)
        let locationInView = convert(event.locationInWindow, from: nil)
        return NSRect(
            x: locationInView.x - previewSize.width / 2,
            y: locationInView.y - previewSize.height / 2,
            width: previewSize.width,
            height: previewSize.height
        )
    }

    private func dragPreviewSize(for image: NSImage?) -> NSSize {
        let maxDimension: CGFloat = 96

        guard let image else {
            return NSSize(width: 64, height: 64)
        }

        let size = image.size
        if size.width <= 0 || size.height <= 0 {
            return NSSize(width: 64, height: 64)
        }

        let scale = min(maxDimension / size.width, maxDimension / size.height, 1)
        return NSSize(width: size.width * scale, height: size.height * scale)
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

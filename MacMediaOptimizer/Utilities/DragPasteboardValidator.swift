import AppKit

enum DragPasteboardValidator {
    static func hasSupportedFilePayload(on pasteboard: NSPasteboard) -> Bool {
        if let filenames = pasteboard.propertyList(
            forType: NSPasteboard.PasteboardType("NSFilenamesPboardType")
        ) as? [String],
           filenames.contains(where: { !$0.isEmpty }) {
            return true
        }

        if let urlString = pasteboard.string(forType: .fileURL),
           let url = URL(string: urlString),
           url.isFileURL {
            return true
        }

        if let data = pasteboard.data(forType: .fileURL),
           let url = URL(dataRepresentation: data, relativeTo: nil),
           url.isFileURL {
            return true
        }

        return false
    }

    static func droppedFileURLs(from pasteboard: NSPasteboard) -> [URL] {
        var urls: [URL] = []

        let options: [NSPasteboard.ReadingOptionKey: Any] = [
            .urlReadingFileURLsOnly: false
        ]
        if let read = pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL] {
            urls.append(contentsOf: read)
        }

        if urls.isEmpty,
           let paths = pasteboard.propertyList(
               forType: NSPasteboard.PasteboardType("NSFilenamesPboardType")
           ) as? [String] {
            urls.append(contentsOf: paths.map { URL(fileURLWithPath: $0) })
        }

        var seen = Set<String>()
        return urls.filter { seen.insert($0.path).inserted }
    }
}

import AppKit
import QuickLookUI

@MainActor
enum QuickLookPreview {
    private static var dataSource: PreviewDataSource?
    private static var currentURL: URL?

    @discardableResult
    static func toggle(url: URL) -> Bool {
        if isShowing(url: url) {
            close()
            return false
        }
        show(url: url)
        return true
    }

    static func isShowing(url: URL) -> Bool {
        guard currentURL == url,
              let panel = QLPreviewPanel.shared() else {
            return false
        }
        return panel.isVisible
    }

    static func close(url: URL) {
        guard currentURL == url else { return }
        close()
    }

    private static func show(url: URL) {
        dataSource = PreviewDataSource(url: url)
        currentURL = url
        guard let panel = QLPreviewPanel.shared() else { return }
        panel.dataSource = dataSource
        panel.makeKeyAndOrderFront(nil)
    }

    private static func close() {
        QLPreviewPanel.shared()?.orderOut(nil)
        currentURL = nil
        dataSource = nil
    }
}

private final class PreviewDataSource: NSObject, QLPreviewPanelDataSource {
    let url: URL

    init(url: URL) {
        self.url = url
    }

    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int {
        1
    }

    func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> QLPreviewItem! {
        url as NSURL
    }
}

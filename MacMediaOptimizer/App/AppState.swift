import AppKit
import Combine
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class AppState: ObservableObject {
    let coordinator = OptimizationCoordinator()
    let shelfController = DropShelfPanelController()
    let dragShelfMonitor = DragShelfMonitor()
    let hotFolderWatcher = HotFolderWatcher()
    let toolInstaller = ToolInstaller()

    private var cancellables = Set<AnyCancellable>()

    init() {
        coordinator.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        shelfController.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        dragShelfMonitor.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        toolInstaller.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }

    func bootstrap() {
        shelfController.configure(appState: self)
        dragShelfMonitor.start(shelfController: shelfController)
        configureHotFolder()
        hotFolderWatcher.onNewFile = { [weak self] url in
            self?.coordinator.enqueue(urls: [url])
        }
    }

    func handleDrop(providers: [NSItemProvider]) {
        Task {
            var urls: [URL] = []
            for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                if let url = await loadFileURL(from: provider) {
                    urls.append(url)
                }
            }
            if !urls.isEmpty {
                coordinator.enqueue(urls: urls)
            }
        }
    }

    func toggleShelf() {
        shelfController.toggleManual()
    }

    func configureHotFolder() {
        guard AppSettings.hotFolderEnabled, let url = AppSettings.resolveHotFolder() else {
            hotFolderWatcher.stop()
            return
        }
        hotFolderWatcher.start(url: url)
    }

    func setHotFolder(url: URL?) {
        if let url {
            AppSettings.setHotFolder(url)
            AppSettings.hotFolderEnabled = true
            hotFolderWatcher.start(url: url)
        } else {
            AppSettings.hotFolderEnabled = false
            AppSettings.hotFolderPath = nil
            hotFolderWatcher.stop()
        }
    }

    private func loadFileURL(from provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                if let url = item as? URL {
                    continuation.resume(returning: url)
                } else if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                    continuation.resume(returning: url)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }
}

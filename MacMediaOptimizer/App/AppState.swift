import AppKit
import Combine
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class AppState: ObservableObject {
    static let supportedDropTypes: [UTType] = [.fileURL, .image]

    let statsStore = StatsStore()
    let coordinator: OptimizationCoordinator
    let shelfController = DropShelfPanelController()
    let dragShelfMonitor = DragShelfMonitor()
    let hotFolderWatcher = HotFolderWatcher()
    let toolInstaller = ToolInstaller()

    private var cancellables = Set<AnyCancellable>()
    private var didBootstrap = false

    init() {
        coordinator = OptimizationCoordinator(statsStore: statsStore)

        coordinator.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        statsStore.objectWillChange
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

        bootstrap()
    }

    func bootstrap() {
        guard !didBootstrap else { return }
        didBootstrap = true

        shelfController.configure(appState: self)
        dragShelfMonitor.start(appState: self, shelfController: shelfController)
        configureHotFolder()
        hotFolderWatcher.onNewFile = { [weak self] url in
            self?.coordinator.enqueue(urls: [url])
        }
        LaunchAtLoginManager.syncWithStoredPreference()
    }

    func handleDrop(providers: [NSItemProvider]) {
        Task {
            var urls: [URL] = []

            for provider in providers {
                if let url = await loadFileURL(from: provider) {
                    urls.append(url)
                } else if let url = await loadImageFile(from: provider) {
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
        guard AppSettings.hotFolderEnabled else {
            hotFolderWatcher.stop()
            return
        }
        let urls = AppSettings.resolveWatchFolders()
        guard !urls.isEmpty else {
            hotFolderWatcher.stop()
            return
        }
        hotFolderWatcher.start(urls: urls)
    }

    func addWatchFolder(url: URL) {
        AppSettings.addWatchFolder(url)
        AppSettings.hotFolderEnabled = true
        configureHotFolder()
    }

    func removeWatchFolder(path: String) {
        AppSettings.removeWatchFolder(at: path)
        configureHotFolder()
    }

    func setHotFolder(url: URL?) {
        if let url {
            addWatchFolder(url: url)
        } else {
            AppSettings.hotFolderEnabled = false
            AppSettings.watchFolderPaths = []
            AppSettings.watchFolderBookmarks = []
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

    private func loadImageFile(from provider: NSItemProvider) async -> URL? {
        guard let type = imageType(from: provider) else { return nil }

        return await withCheckedContinuation { continuation in
            provider.loadDataRepresentation(forTypeIdentifier: type.identifier) { data, _ in
                guard let data, !data.isEmpty else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: Self.writeTemporaryDropFile(data: data, type: type))
            }
        }
    }

    private func imageType(from provider: NSItemProvider) -> UTType? {
        provider.registeredTypeIdentifiers.compactMap(UTType.init)
            .first { $0.conforms(to: .image) }
    }

    nonisolated private static func writeTemporaryDropFile(data: Data, type: UTType) -> URL? {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("MacMediaOptimizerDrops", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let ext = type.preferredFilenameExtension ?? "image"
            let url = directory.appendingPathComponent(UUID().uuidString).appendingPathExtension(ext)
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}

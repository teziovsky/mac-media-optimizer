import AppKit
import Combine
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class AppState: ObservableObject {
    static let supportedDropTypes: [UTType] = [.fileURL, .folder, .directory, .image]

    let statsStore = StatsStore()
    let coordinator: OptimizationCoordinator
    let shelfController = DropShelfPanelController()
    let jobTilesController = FloatingJobTilesPanelController()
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

        jobTilesController.objectWillChange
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
        jobTilesController.configure(appState: self)
        dragShelfMonitor.start(appState: self, shelfController: shelfController)

        coordinator.$jobs
            .map { !$0.isEmpty }
            .removeDuplicates()
            .sink { [weak self] hasJobs in
                self?.jobTilesController.syncVisibility(hasJobs: hasJobs)
            }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(
            for: NSApplication.didChangeScreenParametersNotification
        )
        .sink { [weak self] _ in
            self?.shelfController.repositionIfVisible()
            self?.jobTilesController.repositionIfVisible()
        }
        .store(in: &cancellables)
        configureHotFolder()
        hotFolderWatcher.onNewFile = { [weak self] url in
            self?.coordinator.enqueue(urls: [url])
        }
        LaunchAtLoginManager.syncWithStoredPreference()
    }

    func handleDrop(
        providers: [NSItemProvider], processAssignment: ProcessAssignment = .standard,
        processLabel: String? = nil
    ) {
        Task {
            var urls: [URL] = []

            for provider in providers {
                if let url = await loadDroppedURL(from: provider) {
                    urls.append(url)
                } else if let url = await loadImageFile(from: provider) {
                    urls.append(url)
                }
            }

            enqueueExpandedURLs(
                urls,
                processAssignment: processAssignment,
                processLabel: processLabel
            )
        }
    }

    func handleDrop(
        urls: [URL],
        processAssignment: ProcessAssignment = .standard,
        processLabel: String? = nil
    ) {
        enqueueExpandedURLs(
            urls,
            processAssignment: processAssignment,
            processLabel: processLabel
        )
    }

    private func enqueueExpandedURLs(
        _ urls: [URL],
        processAssignment: ProcessAssignment,
        processLabel: String?
    ) {
        let expandedURLs = SupportedMediaCollector.expandedDropURLs(from: urls)
        guard !expandedURLs.isEmpty else { return }
        coordinator.enqueue(
            urls: expandedURLs,
            processAssignment: processAssignment,
            processLabel: processLabel
        )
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

    private func loadDroppedURL(from provider: NSItemProvider) async -> URL? {
        if provider.canLoadObject(ofClass: URL.self) {
            let loadedURL: URL? = await withCheckedContinuation { continuation in
                provider.loadObject(ofClass: URL.self) { object, _ in
                    continuation.resume(returning: object as? URL)
                }
            }
            if let loadedURL {
                return loadedURL
            }
        }

        for typeIdentifier in [UTType.fileURL.identifier, UTType.folder.identifier] {
            guard provider.hasItemConformingToTypeIdentifier(typeIdentifier) else { continue }
            if let url = await loadFileURL(from: provider, typeIdentifier: typeIdentifier) {
                return url
            }
        }

        return nil
    }

    private func loadFileURL(
        from provider: NSItemProvider, typeIdentifier: String = UTType.fileURL.identifier
    ) async -> URL? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: typeIdentifier, options: nil) { item, _ in
                if let url = item as? URL {
                    continuation.resume(returning: url)
                } else if let data = item as? Data,
                    let url = URL(dataRepresentation: data, relativeTo: nil)
                {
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
            try FileManager.default.createDirectory(
                at: directory, withIntermediateDirectories: true)
            let ext = type.preferredFilenameExtension ?? "image"
            let url = directory.appendingPathComponent(UUID().uuidString).appendingPathExtension(
                ext)
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}

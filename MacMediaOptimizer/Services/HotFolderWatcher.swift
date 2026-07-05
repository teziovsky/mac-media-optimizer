import Foundation

final class HotFolderWatcher: ObservableObject {
    @Published private(set) var watchedURLs: [URL] = []
    @Published private(set) var isWatching = false

    var onNewFile: ((URL) -> Void)?

    private var stream: FSEventStreamRef?
    private var knownFilesByDirectory: [String: Set<String>] = [:]

    func start(urls: [URL]) {
        DispatchQueue.main.async {
            self.stopInternal()
            let validURLs = urls.filter { FileManager.default.fileExists(atPath: $0.path) }
            guard !validURLs.isEmpty else {
                self.watchedURLs = []
                self.isWatching = false
                return
            }

            self.watchedURLs = validURLs
            self.knownFilesByDirectory = Dictionary(
                uniqueKeysWithValues: validURLs.map { url in
                    (url.path, Set(self.listFiles(in: url)))
                }
            )
            self.isWatching = true
            self.startStream(for: validURLs)
        }
    }

    func stop() {
        DispatchQueue.main.async {
            self.stopInternal()
        }
    }

    private func stopInternal() {
        if let stream {
            FSEventStreamStop(stream)
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
        }
        stream = nil
        watchedURLs = []
        knownFilesByDirectory = [:]
        isWatching = false
    }

    private func startStream(for urls: [URL]) {
        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )

        let paths = urls.map(\.path) as CFArray
        stream = FSEventStreamCreate(
            kCFAllocatorDefault,
            hotFolderEventCallback,
            &context,
            paths,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.5,
            FSEventStreamCreateFlags(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagUseCFTypes)
        )

        if let stream {
            FSEventStreamSetDispatchQueue(stream, DispatchQueue.main)
            FSEventStreamStart(stream)
        }
    }

    fileprivate func handleChange() {
        for watchedURL in watchedURLs {
            scanDirectory(watchedURL)
        }
    }

    private func scanDirectory(_ directoryURL: URL) {
        let directoryPath = directoryURL.path
        let current = Set(listFiles(in: directoryURL))
        let known = knownFilesByDirectory[directoryPath] ?? []
        let added = current.subtracting(known)
        knownFilesByDirectory[directoryPath] = current

        for path in added {
            let url = URL(fileURLWithPath: path)
            guard MediaTypeDetector.isSupported(url) else { continue }
            guard !OutputPathBuilder.isGeneratedOutput(for: url) else { continue }
            onNewFile?(url)
        }
    }

    private func listFiles(in directory: URL) -> [String] {
        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        return contents
            .filter { (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true }
            .map(\.path)
    }

    deinit {
        if let stream {
            FSEventStreamStop(stream)
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
        }
    }
}

private func hotFolderEventCallback(
    _: ConstFSEventStreamRef,
    info: UnsafeMutableRawPointer?,
    _: Int,
    _: UnsafeMutableRawPointer,
    _: UnsafePointer<FSEventStreamEventFlags>,
    _: UnsafePointer<FSEventStreamEventId>
) {
    guard let info else { return }
    let watcher = Unmanaged<HotFolderWatcher>.fromOpaque(info).takeUnretainedValue()
    watcher.handleChange()
}

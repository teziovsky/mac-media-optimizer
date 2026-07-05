import Foundation

final class HotFolderWatcher: ObservableObject {
    @Published private(set) var watchedURL: URL?
    @Published private(set) var isWatching = false

    var onNewFile: ((URL) -> Void)?

    private var stream: FSEventStreamRef?
    private var knownFiles: Set<String> = []

    func start(url: URL) {
        DispatchQueue.main.async {
            self.stopInternal()
            self.watchedURL = url
            self.knownFiles = Set(self.listFiles(in: url))
            self.isWatching = true
            self.startStream(for: url)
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
        isWatching = false
    }

    private func startStream(for url: URL) {
        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )

        let paths = [url.path] as CFArray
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
        guard let watchedURL else { return }
        let current = Set(listFiles(in: watchedURL))
        let added = current.subtracting(knownFiles)
        knownFiles = current
        for path in added {
            let url = URL(fileURLWithPath: path)
            if MediaTypeDetector.isSupported(url) {
                onNewFile?(url)
            }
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

import Dispatch
import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

/// Monitors `steamapps/` in real time via `DispatchSourceFileSystemObject` and emits
/// updated `SteamGame` manifests whenever `appmanifest_*.acf` files change.
public final class SteamACFWatcher: @unchecked Sendable {
    public typealias ChangeHandler = @Sendable ([SteamGame]) -> Void

    private let directoryURL: URL
    private let parser: VDFParser
    private let queue = DispatchQueue(label: "org.drunkafonwine.steam-acf-watcher", qos: .utility)
    private let lock = NSLock()

    private var fileDescriptor: Int32 = -1
    private var dispatchSource: DispatchSourceFileSystemObject?
    private var debounceWorkItem: DispatchWorkItem?
    private var onChange: ChangeHandler?

    public init(directoryURL: URL, parser: VDFParser = VDFParser()) {
        self.directoryURL = directoryURL
        self.parser = parser
    }

    deinit {
        stop()
    }

    /// Scans `steamapps/*.acf` immediately and starts watching for filesystem mutations.
    public func start(onChange: @escaping ChangeHandler) {
        stop()

        let fm = FileManager.default
        try? fm.createDirectory(at: directoryURL, withIntermediateDirectories: true)

        lock.lock()
        self.onChange = onChange
        lock.unlock()

        // Emit initial snapshot off the calling thread.
        queue.async { [weak self] in
            self?.emitCurrentManifests()
        }

        #if os(macOS)
        let flags = O_EVTONLY
        #else
        let flags = O_RDONLY
        #endif

        let fd = open(directoryURL.path, flags)
        guard fd >= 0 else { return }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .rename, .delete, .extend, .attrib],
            queue: queue
        )

        source.setEventHandler { [weak self] in
            self?.scheduleDebouncedRefresh()
        }

        source.setCancelHandler {
            close(fd)
        }

        lock.lock()
        self.fileDescriptor = fd
        self.dispatchSource = source
        lock.unlock()

        source.resume()
    }

    public func stop() {
        lock.lock()
        debounceWorkItem?.cancel()
        debounceWorkItem = nil
        let source = dispatchSource
        dispatchSource = nil
        fileDescriptor = -1
        onChange = nil
        lock.unlock()

        source?.cancel()
    }

    /// One-shot scan of all `*.acf` manifests currently in `steamapps/`.
    public func scanManifests() -> [SteamGame] {
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        let acfURLs = urls.filter { $0.pathExtension.lowercased() == "acf" }
        var games: [SteamGame] = []
        games.reserveCapacity(acfURLs.count)

        for url in acfURLs {
            guard let raw = try? String(contentsOf: url, encoding: .utf8),
                  let game = try? parser.parseSteamGame(fromACF: raw, manifestURL: url) else {
                continue
            }
            games.append(game)
        }

        return games.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func scheduleDebouncedRefresh() {
        lock.lock()
        debounceWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.emitCurrentManifests()
        }
        debounceWorkItem = item
        lock.unlock()

        queue.asyncAfter(deadline: .now() + .milliseconds(350), execute: item)
    }

    private func emitCurrentManifests() {
        let games = scanManifests()
        lock.lock()
        let handler = onChange
        lock.unlock()
        handler?(games)
    }
}

import Foundation

public struct RepairReport: Equatable, Sendable {
    public let killedProcesses: Bool
    public let clearedCacheBytes: Int64
    public let clearedCacheItems: Int
    public let backedUpRegistryFiles: [String]
    public let resetRegistry: Bool
    public let backupDirectoryURL: URL?
}

/// Implements the single-click "Repair Game" self-healing pipeline:
/// 1. Force-kills hung Wine processes
/// 2. Flushes DirectX / DXVK / DXMT shader caches
/// 3. Backs up and resets Wine registry files, then refreshes via `wineboot -u`
public struct SelfHealingService: Sendable {
    public let paths: AppPaths
    public let runner: WineProcessRunner
    public let environmentBuilder: WineEnvironmentBuilder

    private static let registryFileNames = ["system.reg", "user.reg", "userdef.reg"]

    public init(
        paths: AppPaths,
        runner: WineProcessRunner,
        environmentBuilder: WineEnvironmentBuilder? = nil
    ) {
        self.paths = paths
        self.runner = runner
        self.environmentBuilder = environmentBuilder ?? WineEnvironmentBuilder(paths: paths)
    }

    public func repair(
        prefixName: String,
        wineBinaryURL: URL?,
        wineserverBinaryURL: URL?,
        resetRegistry: Bool = true,
        onLog: WineProcessRunner.LogHandler? = nil
    ) async throws -> RepairReport {
        let prefixURL = paths.prefixURL(named: prefixName)
        onLog?("[REPAIR] Starting self-healing for prefix '\(prefixName)'...")

        // Step 1: Gracefully stop wineserver, then force-kill hung Wine processes.
        let killed = await forceKillWineProcesses(
            prefixURL: prefixURL,
            wineserverBinaryURL: wineserverBinaryURL,
            onLog: onLog
        )

        // Step 2: Flush DirectX / DXVK / DXMT shader caches.
        let (clearedItems, clearedBytes) = flushShaderCaches(prefixURL: prefixURL, onLog: onLog)

        // Step 3: Back up and reset Wine registry files (game files under drive_c are preserved).
        var backedUp: [String] = []
        var backupDir: URL?
        var didReset = false

        if resetRegistry && FileManager.default.fileExists(atPath: prefixURL.path) {
            let result = try backupAndResetRegistry(in: prefixURL, prefixName: prefixName, onLog: onLog)
            backedUp = result.files
            backupDir = result.backupURL
            didReset = !backedUp.isEmpty

            if let wineBinaryURL {
                let env = environmentBuilder.buildEnvironment(prefixURL: prefixURL, backend: .wined3d)
                onLog?("[REPAIR] Rebuilding Wine registry via wineboot -u...")
                _ = try? await runner.run(
                    executableURL: wineBinaryURL,
                    arguments: ["wineboot", "-u"],
                    environment: env,
                    onLog: onLog
                )
            }
        }

        onLog?("[REPAIR] Completed. Cleared \(clearedItems) cache item(s), reset registry: \(didReset).")
        return RepairReport(
            killedProcesses: killed,
            clearedCacheBytes: clearedBytes,
            clearedCacheItems: clearedItems,
            backedUpRegistryFiles: backedUp,
            resetRegistry: didReset,
            backupDirectoryURL: backupDir
        )
    }

    private func forceKillWineProcesses(
        prefixURL: URL,
        wineserverBinaryURL: URL?,
        onLog: WineProcessRunner.LogHandler?
    ) async -> Bool {
        await runner.terminateAll()
        var triggeredKill = false

        if let wineserverBinaryURL, FileManager.default.isExecutableFile(atPath: wineserverBinaryURL.path) {
            let env = ["WINEPREFIX": prefixURL.path]
            _ = try? await runner.run(
                executableURL: wineserverBinaryURL,
                arguments: ["-k"],
                environment: env,
                onLog: onLog
            )
            triggeredKill = true
        }

        // Best-effort SIGKILL cleanup for stubborn Wine helper processes.
        let targets = ["wineserver", "wine64-preloader", "wine-preloader", "wine64", "wine"]
        for name in targets {
            let pkill = Process()
            pkill.executableURL = URL(fileURLWithPath: "/usr/bin/pkill")
            pkill.arguments = ["-9", "-x", name]
            pkill.standardOutput = Pipe()
            pkill.standardError = Pipe()
            if (try? pkill.run()) != nil {
                pkill.waitUntilExit()
                if pkill.terminationStatus == 0 {
                    triggeredKill = true
                    onLog?("[REPAIR] Terminated hung process: \(name)")
                }
            }
        }

        return triggeredKill
    }

    private func flushShaderCaches(
        prefixURL: URL,
        onLog: WineProcessRunner.LogHandler?
    ) -> (items: Int, bytes: Int64) {
        let fm = FileManager.default
        var removedItems = 0
        var removedBytes: Int64 = 0

        let cacheRoots: [URL] = [
            paths.shaderCacheDirectory,
            prefixURL.appendingPathComponent("drive_c/users/crossover/AppData/Local/D3DSCache", isDirectory: true),
            prefixURL.appendingPathComponent("drive_c/users/\(NSUserName())/AppData/Local/D3DSCache", isDirectory: true)
        ]

        for root in cacheRoots where fm.fileExists(atPath: root.path) {
            let size = directorySize(at: root)
            if (try? fm.removeItem(at: root)) != nil {
                removedItems += 1
                removedBytes += size
                onLog?("[REPAIR] Flushed shader cache: \(root.lastPathComponent)")
            }
        }

        // Remove loose *.dxvk-cache files inside the prefix.
        if let enumerator = fm.enumerator(at: prefixURL, includingPropertiesForKeys: [.fileSizeKey]) {
            for case let url as URL in enumerator where url.pathExtension.lowercased() == "dxvk-cache" {
                let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
                if (try? fm.removeItem(at: url)) != nil {
                    removedItems += 1
                    removedBytes += size
                }
            }
        }

        try? fm.createDirectory(at: paths.shaderCacheDirectory, withIntermediateDirectories: true)
        return (removedItems, removedBytes)
    }

    private func backupAndResetRegistry(
        in prefixURL: URL,
        prefixName: String,
        onLog: WineProcessRunner.LogHandler?
    ) throws -> (files: [String], backupURL: URL?) {
        let fm = FileManager.default
        let existing = Self.registryFileNames.filter {
            fm.fileExists(atPath: prefixURL.appendingPathComponent($0).path)
        }
        guard !existing.isEmpty else { return ([], nil) }

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withDashSeparatorInDate]
        let stamp = formatter.string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let backupURL = paths.backupsDirectory
            .appendingPathComponent("\(AppPaths.sanitizeDirectoryName(prefixName))-\(stamp)", isDirectory: true)
        try fm.createDirectory(at: backupURL, withIntermediateDirectories: true)

        for fileName in existing {
            let source = prefixURL.appendingPathComponent(fileName)
            let dest = backupURL.appendingPathComponent(fileName)
            try fm.copyItem(at: source, to: dest)
            try fm.removeItem(at: source)
            onLog?("[REPAIR] Backed up and reset \(fileName)")
        }

        return (existing, backupURL)
    }

    private func directorySize(at url: URL) -> Int64 {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey]) else {
            return 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let size = try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                total += Int64(size)
            }
        }
        return total
    }
}

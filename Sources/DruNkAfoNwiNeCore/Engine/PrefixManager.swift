import Foundation

/// Creates, configures, and maintains Wine prefixes with DXVK-macOS / DXMT DLL deployment.
public struct PrefixManager: Sendable {
    public let paths: AppPaths
    public let runner: WineProcessRunner
    public let environmentBuilder: WineEnvironmentBuilder

    public init(
        paths: AppPaths,
        runner: WineProcessRunner,
        environmentBuilder: WineEnvironmentBuilder? = nil
    ) {
        self.paths = paths
        self.runner = runner
        self.environmentBuilder = environmentBuilder ?? WineEnvironmentBuilder(paths: paths)
    }

    /// Initializes a Wine-WOW64 prefix with `wineboot -u` if not already initialized.
    public func ensurePrefix(
        named name: String,
        wineBinaryURL: URL,
        backend: GraphicsBackend,
        onLog: WineProcessRunner.LogHandler? = nil
    ) async throws -> URL {
        let prefixURL = paths.prefixURL(named: name)
        let fm = FileManager.default
        try fm.createDirectory(at: prefixURL, withIntermediateDirectories: true)

        let systemRegURL = prefixURL.appendingPathComponent("system.reg")
        if !fm.fileExists(atPath: systemRegURL.path) {
            onLog?("[PREFIX] Creating Wine-WOW64 prefix '\(name)' at \(prefixURL.path)")
            let env = environmentBuilder.buildEnvironment(
                prefixURL: prefixURL,
                backend: backend
            )
            _ = try await runner.run(
                executableURL: wineBinaryURL,
                arguments: ["wineboot", "-i"],
                environment: env,
                onLog: onLog
            )
        }

        try deployGraphicsBackend(backend, into: prefixURL, onLog: onLog)
        return prefixURL
    }

    /// Copies DXVK-macOS or DXMT DLLs into the prefix's `system32` / `syswow64` directories when available.
    public func deployGraphicsBackend(
        _ backend: GraphicsBackend,
        into prefixURL: URL,
        onLog: WineProcessRunner.LogHandler? = nil
    ) throws {
        let fm = FileManager.default
        let system32 = prefixURL.appendingPathComponent("drive_c/windows/system32", isDirectory: true)
        let syswow64 = prefixURL.appendingPathComponent("drive_c/windows/syswow64", isDirectory: true)

        switch backend {
        case .dxvk:
            guard fm.fileExists(atPath: paths.dxvkDirectory.path) else { return }
            let x64Count = try copyDLLs(from: paths.dxvkDirectory, matchingFolder: "x64", to: system32)
            let x32Count = try copyDLLs(from: paths.dxvkDirectory, matchingFolder: "x32", to: syswow64)
            if x64Count + x32Count > 0 {
                onLog?("[DXVK] Installed \(x64Count) x64 and \(x32Count) x32 DLL(s).")
            }
        case .dxmt:
            guard fm.fileExists(atPath: paths.dxmtDirectory.path) else { return }
            let x64Count = try copyDLLs(from: paths.dxmtDirectory, matchingFolder: "x86_64-windows", to: system32)
            let x32Count = try copyDLLs(from: paths.dxmtDirectory, matchingFolder: "i386-windows", to: syswow64)
            if x64Count + x32Count > 0 {
                onLog?("[DXMT] Installed \(x64Count) x64 and \(x32Count) x32 DLL(s).")
            }
        case .d3dmetal, .wined3d, .auto:
            break
        }
    }

    /// Locates DLL subdirectories inside an extracted payload archive and copies `.dll` files.
    private func copyDLLs(
        from rootDirectory: URL,
        matchingFolder folderName: String,
        to destinationDirectory: URL
    ) throws -> Int {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: rootDirectory,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }

        var copied = 0
        for case let url as URL in enumerator {
            guard url.lastPathComponent.lowercased() == folderName.lowercased() else { continue }
            guard (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else { continue }

            try fm.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)
            let contents = try fm.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)
            for file in contents where file.pathExtension.lowercased() == "dll" {
                let target = destinationDirectory.appendingPathComponent(file.lastPathComponent)
                if fm.fileExists(atPath: target.path) {
                    try fm.removeItem(at: target)
                }
                try fm.copyItem(at: file, to: target)
                copied += 1
            }
            break
        }
        return copied
    }
}

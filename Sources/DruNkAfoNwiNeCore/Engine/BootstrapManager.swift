import Foundation

public enum BootstrapError: LocalizedError, Sendable {
    case releaseDiscoveryFailed(String)
    case noCompatibleAsset(repository: String)
    case downloadFailed(URL, statusCode: Int)
    case wineBinaryNotFoundAfterExtraction(URL)

    public var errorDescription: String? {
        switch self {
        case .releaseDiscoveryFailed(let message):
            return "Unable to discover latest upstream releases: \(message)"
        case .noCompatibleAsset(let repo):
            return "No compatible macOS archive found in latest release of \(repo)."
        case .downloadFailed(let url, let code):
            return "Download failed for \(url.lastPathComponent) (HTTP \(code))."
        case .wineBinaryNotFoundAfterExtraction(let dir):
            return "Extracted Wine archive did not contain a runnable wine executable in \(dir.path)."
        }
    }
}

/// Orchestrates zero-touch first-launch installation of Gcenx Wine-WOW64, DXVK-macOS, and DXMT
/// into `~/Library/Application Support/DruNkAfoNwiNe`.
public actor BootstrapManager {
    public typealias ProgressHandler = @Sendable (BootstrapProgress) -> Void

    private static let wineRepo = "Gcenx/macOS_Wine_builds"
    private static let dxvkRepo = "Gcenx/DXVK-macOS"
    private static let dxmtRepo = "3Shain/dxmt"

    private let paths: AppPaths
    private let session: URLSession
    private let extractor: ArchiveExtractor

    public init(
        paths: AppPaths,
        session: URLSession = .shared,
        extractor: ArchiveExtractor = ArchiveExtractor()
    ) {
        self.paths = paths
        self.session = session
        self.extractor = extractor
    }

    /// Inspects local disk for installed Wine-WOW64, DXVK-macOS, DXMT, and system D3DMetal.
    public func inspectRuntime() -> RuntimeStatus {
        let fm = FileManager.default
        let wineBin = locateExecutable(named: ["wine", "wine64"], inside: paths.wineDirectory)
        let wineserverBin = locateExecutable(named: ["wineserver"], inside: paths.wineDirectory)
        let installedManifest = loadInstalledManifest()

        let dxvkExists = fm.fileExists(atPath: paths.dxvkDirectory.path) && directoryHasDLLs(paths.dxvkDirectory)
        let dxmtExists = fm.fileExists(atPath: paths.dxmtDirectory.path) && directoryHasDLLs(paths.dxmtDirectory)
        let d3dmetalPath = "/Library/Developer/Toolchains/D3DMetal" // Standard optional GPTK check path.
        let d3dmetalAvailable = fm.fileExists(atPath: d3dmetalPath)

        return RuntimeStatus(
            isReady: wineBin != nil,
            wineBinaryURL: wineBin,
            wineserverBinaryURL: wineserverBin,
            wineVersion: installedManifest?.wine.version,
            dxvkInstalled: dxvkExists,
            dxvkVersion: dxvkExists ? installedManifest?.dxvk?.version : nil,
            dxmtInstalled: dxmtExists,
            dxmtVersion: dxmtExists ? installedManifest?.dxmt?.version : nil,
            d3dmetalAvailable: d3dmetalAvailable
        )
    }

    /// Runs the automated first-launch bootstrap pipeline.
    public func bootstrap(
        customManifestURL: URL? = nil,
        forceReinstall: Bool = false,
        onProgress: ProgressHandler? = nil
    ) async throws -> RuntimeStatus {
        try paths.ensureDirectoriesExist()
        onProgress?(BootstrapProgress(stage: .checkingLocalRuntime, fractionCompleted: 0.05, message: "Checking installed runtimes..."))

        if !forceReinstall {
            let existing = inspectRuntime()
            if existing.isReady {
                onProgress?(BootstrapProgress(stage: .ready, fractionCompleted: 1.0, message: "Runtime already installed."))
                return existing
            }
        }

        onProgress?(BootstrapProgress(stage: .discoveringReleases, fractionCompleted: 0.12, message: "Resolving Wine-WOW64, DXVK-macOS, and DXMT releases..."))
        let manifest: EngineManifest
        if let customManifestURL {
            manifest = try await fetchManifest(from: customManifestURL)
        } else {
            manifest = try await discoverLatestManifest()
        }

        // 1. Wine-WOW64 (required)
        let wineArchive = try await downloadVerifyAndExtract(
            asset: manifest.wine,
            destination: paths.wineDirectory,
            downloadStage: .downloadingWine,
            verifyStage: .verifyingWine,
            extractStage: .extractingWine,
            baseProgress: 0.18,
            span: 0.42,
            onProgress: onProgress
        )
        _ = wineArchive

        guard locateExecutable(named: ["wine", "wine64"], inside: paths.wineDirectory) != nil else {
            throw BootstrapError.wineBinaryNotFoundAfterExtraction(paths.wineDirectory)
        }

        // 2. DXVK-macOS (best-effort optional acceleration layer)
        if let dxvk = manifest.dxvk {
            do {
                _ = try await downloadVerifyAndExtract(
                    asset: dxvk,
                    destination: paths.dxvkDirectory,
                    downloadStage: .downloadingDXVK,
                    verifyStage: .verifyingDXVK,
                    extractStage: .extractingDXVK,
                    baseProgress: 0.62,
                    span: 0.18,
                    onProgress: onProgress
                )
            } catch {
                onProgress?(BootstrapProgress(stage: .extractingDXVK, fractionCompleted: 0.80, message: "Skipping DXVK-macOS: \(error.localizedDescription)"))
            }
        }

        // 3. DXMT (best-effort optional Metal translation layer)
        if let dxmt = manifest.dxmt {
            do {
                _ = try await downloadVerifyAndExtract(
                    asset: dxmt,
                    destination: paths.dxmtDirectory,
                    downloadStage: .downloadingDXMT,
                    verifyStage: .verifyingDXMT,
                    extractStage: .extractingDXMT,
                    baseProgress: 0.81,
                    span: 0.16,
                    onProgress: onProgress
                )
            } catch {
                onProgress?(BootstrapProgress(stage: .extractingDXMT, fractionCompleted: 0.97, message: "Skipping DXMT: \(error.localizedDescription)"))
            }
        }

        try saveInstalledManifest(manifest)
        let status = inspectRuntime()
        onProgress?(BootstrapProgress(stage: .ready, fractionCompleted: 1.0, message: "DruNkAfoNwiNe engine is ready."))
        return status
    }

    // MARK: - Manifest Discovery

    private func fetchManifest(from url: URL) async throws -> EngineManifest {
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw BootstrapError.releaseDiscoveryFailed("Manifest HTTP error from \(url.absoluteString).")
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(EngineManifest.self, from: data)
    }

    private func discoverLatestManifest() async throws -> EngineManifest {
        let wine = try await discoverLatestGitHubAsset(
            repository: Self.wineRepo,
            id: "wine-wow64",
            displayName: "Gcenx Wine-WOW64",
            predicate: { name in
                let lower = name.lowercased()
                return lower.contains("osx64") && (lower.hasSuffix(".tar.xz") || lower.hasSuffix(".tar.gz"))
            }
        )

        let dxvk = try? await discoverLatestGitHubAsset(
            repository: Self.dxvkRepo,
            id: "dxvk-macos",
            displayName: "DXVK-macOS",
            predicate: { name in
                let lower = name.lowercased()
                return lower.contains("dxvk") && (lower.hasSuffix(".tar.gz") || lower.hasSuffix(".tar.xz") || lower.hasSuffix(".zip"))
            }
        )

        let dxmt = try? await discoverLatestGitHubAsset(
            repository: Self.dxmtRepo,
            id: "dxmt",
            displayName: "DXMT",
            predicate: { name in
                let lower = name.lowercased()
                return lower.contains("dxmt") && lower.contains("builtin") && (lower.hasSuffix(".tar.gz") || lower.hasSuffix(".zip"))
            }
        )

        return EngineManifest(wine: wine, dxvk: dxvk, dxmt: dxmt, fetchedAt: Date())
    }

    private func discoverLatestGitHubAsset(
        repository: String,
        id: String,
        displayName: String,
        predicate: (String) -> Bool
    ) async throws -> EngineAsset {
        guard let apiURL = URL(string: "https://api.github.com/repos/\(repository)/releases/latest") else {
            throw BootstrapError.releaseDiscoveryFailed("Invalid repository URL for \(repository).")
        }

        var request = URLRequest(url: apiURL)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("DruNkAfoNwiNe/0.1", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw BootstrapError.releaseDiscoveryFailed("GitHub API returned non-2xx for \(repository).")
        }

        let release = try JSONDecoder().decode(GitHubReleaseResponse.self, from: data)
        guard let asset = release.assets.first(where: { predicate($0.name) }),
              let downloadURL = URL(string: asset.browserDownloadURL) else {
            throw BootstrapError.noCompatibleAsset(repository: repository)
        }

        return EngineAsset(
            id: id,
            displayName: displayName,
            version: release.tagName,
            downloadURL: downloadURL,
            sha256: asset.digest,
            archiveFileName: asset.name
        )
    }

    // MARK: - Download, Verify & Extract

    @discardableResult
    private func downloadVerifyAndExtract(
        asset: EngineAsset,
        destination: URL,
        downloadStage: BootstrapStage,
        verifyStage: BootstrapStage,
        extractStage: BootstrapStage,
        baseProgress: Double,
        span: Double,
        onProgress: ProgressHandler?
    ) async throws -> URL {
        let localArchive = paths.downloadsDirectory.appendingPathComponent(asset.archiveFileName)
        onProgress?(BootstrapProgress(
            stage: downloadStage,
            fractionCompleted: baseProgress,
            message: "Downloading \(asset.displayName) \(asset.version)..."
        ))

        let (tempURL, response) = try await session.download(from: asset.downloadURL)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw BootstrapError.downloadFailed(asset.downloadURL, statusCode: status)
        }

        let fm = FileManager.default
        if fm.fileExists(atPath: localArchive.path) {
            try fm.removeItem(at: localArchive)
        }
        try fm.moveItem(at: tempURL, to: localArchive)

        if let sha = asset.sha256, !sha.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            onProgress?(BootstrapProgress(
                stage: verifyStage,
                fractionCompleted: baseProgress + span * 0.65,
                message: "Verifying SHA-256 checksum for \(asset.archiveFileName)..."
            ))
            try ChecksumVerifier.verify(fileURL: localArchive, expectedSHA256: sha)
        }

        onProgress?(BootstrapProgress(
            stage: extractStage,
            fractionCompleted: baseProgress + span * 0.80,
            message: "Extracting \(asset.displayName)..."
        ))
        try extractor.extract(archiveURL: localArchive, to: destination)

        return localArchive
    }

    // MARK: - Helpers

    private func locateExecutable(named candidates: [String], inside root: URL) -> URL? {
        let fm = FileManager.default
        guard fm.fileExists(atPath: root.path),
              let enumerator = fm.enumerator(
                  at: root,
                  includingPropertiesForKeys: [.isRegularFileKey, .isExecutableKey],
                  options: [.skipsHiddenFiles]
              ) else {
            return nil
        }

        let candidateSet = Set(candidates.map { $0.lowercased() })
        for case let url as URL in enumerator {
            guard candidateSet.contains(url.lastPathComponent.lowercased()) else { continue }
            guard url.deletingLastPathComponent().lastPathComponent.lowercased() == "bin" else { continue }
            if fm.isExecutableFile(atPath: url.path) {
                return url
            }
        }
        return nil
    }

    private func directoryHasDLLs(_ root: URL) -> Bool {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(at: root, includingPropertiesForKeys: nil) else {
            return false
        }
        for case let url as URL in enumerator {
            if url.pathExtension.lowercased() == "dll" {
                return true
            }
        }
        return false
    }

    private func saveInstalledManifest(_ manifest: EngineManifest) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(manifest)
        try data.write(to: paths.installedManifestURL, options: .atomic)
    }

    private func loadInstalledManifest() -> EngineManifest? {
        guard let data = try? Data(contentsOf: paths.installedManifestURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(EngineManifest.self, from: data)
    }
}

private struct GitHubReleaseResponse: Decodable {
    let tagName: String
    let assets: [GitHubAsset]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case assets
    }
}

private struct GitHubAsset: Decodable {
    let name: String
    let browserDownloadURL: String
    let digest: String?

    enum CodingKeys: String, CodingKey {
        case name
        case browserDownloadURL = "browser_download_url"
        case digest
    }
}

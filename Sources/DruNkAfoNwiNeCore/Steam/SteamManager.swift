import Foundation

public enum SteamError: LocalizedError, Sendable {
    case steamNotInstalled
    case installerDownloadFailed(statusCode: Int)
    case invalidAppID(String)

    public var errorDescription: String? {
        switch self {
        case .steamNotInstalled:
            return "Windows Steam is not installed in the managed prefix yet."
        case .installerDownloadFailed(let code):
            return "Failed to download SteamSetup.exe (HTTP \(code))."
        case .invalidAppID(let appID):
            return "Invalid Steam AppID: \(appID)"
        }
    }
}

/// Manages one-click Windows Steam deployment, CEF crash-prevention flags, and direct `-applaunch` execution.
public struct SteamManager: Sendable {
    public static let officialInstallerURL = URL(string: "https://cdn.akamai.steamstatic.com/client/installer/SteamSetup.exe")!
    public static let defaultCEFFlags: [String] = ["-no-sandbox", "-cef-disable-gpu"]

    public let paths: AppPaths
    public let runner: WineProcessRunner
    public let prefixManager: PrefixManager
    public let environmentBuilder: WineEnvironmentBuilder
    private let session: URLSession

    public init(
        paths: AppPaths,
        runner: WineProcessRunner,
        prefixManager: PrefixManager? = nil,
        environmentBuilder: WineEnvironmentBuilder? = nil,
        session: URLSession = .shared
    ) {
        self.paths = paths
        self.runner = runner
        let envBuilder = environmentBuilder ?? WineEnvironmentBuilder(paths: paths)
        self.environmentBuilder = envBuilder
        self.prefixManager = prefixManager ?? PrefixManager(paths: paths, runner: runner, environmentBuilder: envBuilder)
        self.session = session
    }

    public var isSteamInstalled: Bool {
        FileManager.default.fileExists(atPath: paths.steamExecutableURL(in: paths.steamPrefixURL).path)
    }

    public var steamAppsURL: URL {
        paths.steamAppsDirectory(in: paths.steamPrefixURL)
    }

    /// Downloads Valve's official `SteamSetup.exe` and runs it inside the dedicated `steam` prefix.
    public func installSteam(
        wineBinaryURL: URL,
        onLog: WineProcessRunner.LogHandler? = nil
    ) async throws {
        try paths.ensureDirectoriesExist()
        let prefixURL = try await prefixManager.ensurePrefix(
            named: "steam",
            wineBinaryURL: wineBinaryURL,
            backend: .wined3d,
            onLog: onLog
        )

        onLog?("[STEAM] Downloading Valve's SteamSetup.exe...")
        let (tempURL, response) = try await session.download(from: Self.officialInstallerURL)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw SteamError.installerDownloadFailed(statusCode: code)
        }

        let fm = FileManager.default
        if fm.fileExists(atPath: paths.steamInstallerURL.path) {
            try fm.removeItem(at: paths.steamInstallerURL)
        }
        try fm.moveItem(at: tempURL, to: paths.steamInstallerURL)

        let env = environmentBuilder.buildEnvironment(
            prefixURL: prefixURL,
            backend: .wined3d,
            executableName: "steam-installer"
        )

        onLog?("[STEAM] Launching Windows Steam installer...")
        _ = try await runner.run(
            executableURL: wineBinaryURL,
            arguments: [paths.steamInstallerURL.path],
            environment: env,
            onLog: onLog
        )
    }

    /// Starts the Windows Steam client with `-no-sandbox -cef-disable-gpu` to avoid black-screen CEF crashes.
    public func launchSteamClient(
        wineBinaryURL: URL,
        silent: Bool = false,
        onLog: WineProcessRunner.LogHandler? = nil
    ) async throws {
        let steamExe = paths.steamExecutableURL(in: paths.steamPrefixURL)
        guard FileManager.default.fileExists(atPath: steamExe.path) else {
            throw SteamError.steamNotInstalled
        }

        var args = [steamExe.path] + Self.defaultCEFFlags
        if silent {
            args.append("-silent")
        }

        let env = environmentBuilder.buildEnvironment(
            prefixURL: paths.steamPrefixURL,
            backend: .wined3d,
            executableName: "steam"
        )

        onLog?("[STEAM] Launching client with flags: \(args.dropFirst().joined(separator: " "))")
        _ = try await runner.run(
            executableURL: wineBinaryURL,
            arguments: args,
            environment: env,
            workingDirectoryURL: steamExe.deletingLastPathComponent(),
            onLog: onLog
        )
    }

    /// Bypasses the Steam client UI by launching directly via `wine steam.exe -applaunch <AppID>`.
    public func launchGame(
        appID: String,
        wineBinaryURL: URL,
        backend: GraphicsBackend = .wined3d,
        dllOverrides: [String: String] = [:],
        extraEnvironment: [String: String] = [:],
        enableHUD: Bool = false,
        onLog: WineProcessRunner.LogHandler? = nil
    ) async throws {
        guard !appID.isEmpty, appID.allSatisfy(\.isNumber) else {
            throw SteamError.invalidAppID(appID)
        }
        let steamExe = paths.steamExecutableURL(in: paths.steamPrefixURL)
        guard FileManager.default.fileExists(atPath: steamExe.path) else {
            throw SteamError.steamNotInstalled
        }

        try prefixManager.deployGraphicsBackend(backend, into: paths.steamPrefixURL, onLog: onLog)

        let env = environmentBuilder.buildEnvironment(
            prefixURL: paths.steamPrefixURL,
            backend: backend,
            dllOverrides: dllOverrides,
            extraEnvironment: extraEnvironment,
            enableHUD: enableHUD,
            executableName: "steam-\(appID)"
        )

        let args = [steamExe.path] + Self.defaultCEFFlags + ["-applaunch", appID]
        onLog?("[STEAM] Launching AppID \(appID) via -applaunch")
        _ = try await runner.run(
            executableURL: wineBinaryURL,
            arguments: args,
            environment: env,
            workingDirectoryURL: steamExe.deletingLastPathComponent(),
            onLog: onLog
        )
    }

    /// Returns the exact argument list used to launch a Steam game (helpful for shortcuts & tests).
    public func launchArguments(forAppID appID: String) -> [String] {
        let steamExe = paths.steamExecutableURL(in: paths.steamPrefixURL)
        return [steamExe.path] + Self.defaultCEFFlags + ["-applaunch", appID]
    }
}

import AppKit
import DruNkAfoNwiNeCore
import Foundation
import SwiftUI

enum SidebarSection: String, CaseIterable, Identifiable {
    case library = "Library"
    case steam = "Steam"
    case activity = "Diagnostics"
    case settings = "Settings"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .library: return "square.grid.2x2.fill"
        case .steam: return "gamecontroller.fill"
        case .activity: return "terminal.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

@MainActor
final class AppViewModel: ObservableObject {
    @Published var selectedSection: SidebarSection = .library
    @Published var games: [GameEntry] = []
    @Published var steamGames: [SteamGame] = []
    @Published var settings: AppSettings
    @Published var runtimeStatus: RuntimeStatus = .notInstalled
    @Published var bootstrapProgress: BootstrapProgress = BootstrapProgress(
        stage: .idle,
        fractionCompleted: 0,
        message: ""
    )
    @Published var isBootstrapping = false
    @Published var isSteamInstalled = false
    @Published var isInstallingSteam = false
    @Published var isDropTargeted = false
    @Published var activeGameIDs: Set<UUID> = []
    @Published var repairInProgressIDs: Set<UUID> = []
    @Published var logs: [String] = []
    @Published var bannerMessage: String?
    @Published var bannerIsError = false
    @Published var searchQuery = ""

    let paths: AppPaths
    private let libraryStore: LibraryStore
    private let bootstrapManager: BootstrapManager
    private let processRunner: WineProcessRunner
    private let environmentBuilder: WineEnvironmentBuilder
    private let prefixManager: PrefixManager
    private let steamManager: SteamManager
    private let profileService: CloudProfileService
    private let selfHealingService: SelfHealingService
    private let shortcutGenerator: ShortcutGenerator
    private let inspector = ExecutableInspector()
    private var acfWatcher: SteamACFWatcher?

    init(paths: AppPaths = AppPaths()) {
        self.paths = paths
        let store = LibraryStore(paths: paths)
        self.libraryStore = store
        self.settings = store.loadSettings()
        self.games = store.loadGames()

        let runner = WineProcessRunner()
        let envBuilder = WineEnvironmentBuilder(paths: paths)
        let prefixMgr = PrefixManager(paths: paths, runner: runner, environmentBuilder: envBuilder)
        let bundledProfilesURL = Self.resolveBundledProfilesURL()

        self.bootstrapManager = BootstrapManager(paths: paths)
        self.processRunner = runner
        self.environmentBuilder = envBuilder
        self.prefixManager = prefixMgr
        self.steamManager = SteamManager(
            paths: paths,
            runner: runner,
            prefixManager: prefixMgr,
            environmentBuilder: envBuilder
        )
        self.profileService = CloudProfileService(paths: paths, bundledDatabaseURL: bundledProfilesURL)
        self.selfHealingService = SelfHealingService(paths: paths, runner: runner, environmentBuilder: envBuilder)
        self.shortcutGenerator = ShortcutGenerator(paths: paths, environmentBuilder: envBuilder)
    }

    var filteredGames: [GameEntry] {
        guard !searchQuery.trimmingCharacters(in: .whitespaces).isEmpty else {
            return games
        }
        return games.filter { $0.title.localizedCaseInsensitiveContains(searchQuery) }
    }

    // MARK: - Lifecycle & Zero-Touch Bootstrap

    func onAppear() {
        Task {
            await refreshRuntimeStatus()
            startSteamACFWatcher()

            if !runtimeStatus.isReady {
                await runBootstrap(forceReinstall: false)
            }

            if settings.enableAutoCloudProfiles,
               let remoteURL = URL(string: settings.cloudProfilesURLString),
               !settings.cloudProfilesURLString.isEmpty {
                do {
                    _ = try await profileService.refresh(from: remoteURL)
                    appendLog("[PROFILES] Synced latest cloud compatibility rules.")
                } catch {
                    appendLog("[PROFILES] Using local rules (remote refresh skipped: \(error.localizedDescription))")
                }
            }
        }
    }

    func refreshRuntimeStatus() async {
        runtimeStatus = await bootstrapManager.inspectRuntime()
        isSteamInstalled = steamManager.isSteamInstalled
    }

    func runBootstrap(forceReinstall: Bool) async {
        guard !isBootstrapping else { return }
        isBootstrapping = true
        bannerMessage = nil

        let customURL = settings.customManifestURLString.isEmpty
            ? nil
            : URL(string: settings.customManifestURLString)

        do {
            let status = try await bootstrapManager.bootstrap(
                customManifestURL: customURL,
                forceReinstall: forceReinstall
            ) { [weak self] progress in
                Task { @MainActor in
                    self?.bootstrapProgress = progress
                    self?.appendLog("[BOOTSTRAP] \(progress.message)")
                }
            }
            runtimeStatus = status
            showBanner("DruNkAfoNwiNe engine is ready.", isError: false)
        } catch {
            bootstrapProgress = BootstrapProgress(
                stage: .failed,
                fractionCompleted: 0,
                message: error.localizedDescription
            )
            showBanner(error.localizedDescription, isError: true)
            appendLog("[BOOTSTRAP][ERR] \(error.localizedDescription)")
        }
        isBootstrapping = false
    }

    // MARK: - Smart Drag & Drop (.exe)

    func handleDroppedURLs(_ urls: [URL]) {
        for url in urls where url.pathExtension.lowercased() == "exe" {
            importExecutable(at: url)
        }
    }

    func importExecutable(at url: URL) {
        Task {
            do {
                let inspection = try inspector.inspect(fileURL: url)
                let matchedRule = await profileService.bestRule(
                    executableName: inspection.fileName,
                    architecture: inspection.architecture
                )

                let requestedBackend: GraphicsBackend = settings.enableAutoCloudProfiles
                    ? (matchedRule?.recommendedBackend ?? settings.defaultBackend)
                    : settings.defaultBackend

                let resolved = environmentBuilder.resolveBackend(
                    requested: requestedBackend,
                    architecture: inspection.architecture,
                    runtimeStatus: runtimeStatus
                )

                let source: GameSource = inspection.kind == .installer ? .installer : .standalone
                let prefixName = AppPaths.sanitizeDirectoryName(inspection.suggestedTitle)

                let entry = GameEntry(
                    title: inspection.suggestedTitle,
                    source: source,
                    executablePath: url.path,
                    workingDirectoryPath: url.deletingLastPathComponent().path,
                    prefixName: source == .installer ? "default" : prefixName,
                    architecture: inspection.architecture,
                    backend: requestedBackend,
                    resolvedBackend: resolved,
                    environment: matchedRule?.environment ?? [:],
                    dllOverrides: matchedRule?.dllOverrides ?? [:],
                    launchArguments: matchedRule?.launchArguments ?? [],
                    appliedProfileID: matchedRule?.id,
                    appliedProfileNotes: matchedRule?.notes,
                    sizeOnDiskBytes: inspection.fileSizeBytes
                )

                games.removeAll { $0.executablePath == url.path }
                games.insert(entry, at: 0)
                persistGames()

                let kindLabel = inspection.kind == .installer ? "installer" : inspection.architecture.displayName
                showBanner("Added '\(entry.title)' (\(kindLabel) → \(resolved.shortLabel)).", isError: false)
                appendLog("[IMPORT] \(entry.title) [\(kindLabel), rule: \(matchedRule?.id ?? "none"), backend: \(resolved.shortLabel)]")
            } catch {
                showBanner("Could not inspect \(url.lastPathComponent): \(error.localizedDescription)", isError: true)
            }
        }
    }

    // MARK: - Launch, Repair & Shortcut

    func launch(_ game: GameEntry) {
        guard let wineBin = runtimeStatus.wineBinaryURL else {
            showBanner("Wine-WOW64 runtime is not installed yet.", isError: true)
            return
        }

        activeGameIDs.insert(game.id)
        if let idx = games.firstIndex(where: { $0.id == game.id }) {
            games[idx].lastPlayedAt = Date()
            persistGames()
        }

        Task {
            defer {
                Task { @MainActor in
                    self.activeGameIDs.remove(game.id)
                }
            }
            do {
                if let appID = game.steamAppID, game.source == .steam {
                    try await steamManager.launchGame(
                        appID: appID,
                        wineBinaryURL: wineBin,
                        backend: game.resolvedBackend,
                        dllOverrides: game.dllOverrides,
                        extraEnvironment: game.environment,
                        enableHUD: settings.enableHUD
                    ) { [weak self] line in
                        Task { @MainActor in self?.appendLog(line) }
                    }
                } else if let exePath = game.executablePath {
                    let prefixURL = try await prefixManager.ensurePrefix(
                        named: game.prefixName,
                        wineBinaryURL: wineBin,
                        backend: game.resolvedBackend
                    ) { [weak self] line in
                        Task { @MainActor in self?.appendLog(line) }
                    }

                    let exeURL = URL(fileURLWithPath: exePath)
                    let env = environmentBuilder.buildEnvironment(
                        prefixURL: prefixURL,
                        backend: game.resolvedBackend,
                        dllOverrides: game.dllOverrides,
                        extraEnvironment: game.environment,
                        enableHUD: settings.enableHUD,
                        executableName: exeURL.lastPathComponent
                    )
                    _ = try await processRunner.run(
                        executableURL: wineBin,
                        arguments: [exePath] + game.launchArguments,
                        environment: env,
                        workingDirectoryURL: exeURL.deletingLastPathComponent()
                    ) { [weak self] line in
                        Task { @MainActor in self?.appendLog(line) }
                    }
                }
            } catch {
                showBanner("Launch failed for '\(game.title)': \(error.localizedDescription)", isError: true)
                appendLog("[LAUNCH][ERR] \(error.localizedDescription)")
            }
        }
    }

    func repair(_ game: GameEntry) {
        repairInProgressIDs.insert(game.id)
        Task {
            defer {
                Task { @MainActor in
                    self.repairInProgressIDs.remove(game.id)
                }
            }
            do {
                let report = try await selfHealingService.repair(
                    prefixName: game.prefixName,
                    wineBinaryURL: runtimeStatus.wineBinaryURL,
                    wineserverBinaryURL: runtimeStatus.wineserverBinaryURL,
                    resetRegistry: true
                ) { [weak self] line in
                    Task { @MainActor in self?.appendLog(line) }
                }
                showBanner(
                    "Repaired '\(game.title)' — cleared \(report.clearedCacheItems) cache item(s) and reset registry safely.",
                    isError: false
                )
            } catch {
                showBanner("Repair failed: \(error.localizedDescription)", isError: true)
            }
        }
    }

    func createShortcut(for game: GameEntry) {
        guard let wineBin = runtimeStatus.wineBinaryURL else {
            showBanner("Install the Wine-WOW64 runtime before creating shortcuts.", isError: true)
            return
        }
        do {
            let appURL = try shortcutGenerator.createShortcut(
                for: game,
                wineBinaryURL: wineBin,
                enableHUD: settings.enableHUD
            )
            if let idx = games.firstIndex(where: { $0.id == game.id }) {
                games[idx].shortcutAppPath = appURL.path
                persistGames()
            }
            showBanner("Created launcher '\(appURL.lastPathComponent)' in ~/Applications.", isError: false)
            appendLog("[SHORTCUT] Created \(appURL.path)")
        } catch {
            showBanner("Shortcut error: \(error.localizedDescription)", isError: true)
        }
    }

    func updateBackend(_ backend: GraphicsBackend, for game: GameEntry) {
        guard let idx = games.firstIndex(where: { $0.id == game.id }) else { return }
        games[idx].backend = backend
        games[idx].resolvedBackend = environmentBuilder.resolveBackend(
            requested: backend,
            architecture: game.architecture,
            runtimeStatus: runtimeStatus
        )
        persistGames()
    }

    func removeGame(_ game: GameEntry) {
        games.removeAll { $0.id == game.id }
        persistGames()
    }

    // MARK: - Steam Integration

    func installWindowsSteam() {
        guard let wineBin = runtimeStatus.wineBinaryURL else {
            showBanner("Wait for Wine-WOW64 bootstrap to complete first.", isError: true)
            return
        }
        isInstallingSteam = true
        Task {
            defer {
                Task { @MainActor in
                    self.isInstallingSteam = false
                    self.isSteamInstalled = self.steamManager.isSteamInstalled
                }
            }
            do {
                try await steamManager.installSteam(wineBinaryURL: wineBin) { [weak self] line in
                    Task { @MainActor in self?.appendLog(line) }
                }
                startSteamACFWatcher()
                showBanner("Windows Steam setup finished.", isError: false)
            } catch {
                showBanner("Steam install failed: \(error.localizedDescription)", isError: true)
            }
        }
    }

    func launchSteamClient(silent: Bool = false) {
        guard let wineBin = runtimeStatus.wineBinaryURL else { return }
        Task {
            do {
                try await steamManager.launchSteamClient(wineBinaryURL: wineBin, silent: silent) { [weak self] line in
                    Task { @MainActor in self?.appendLog(line) }
                }
            } catch {
                showBanner("Failed to launch Steam: \(error.localizedDescription)", isError: true)
            }
        }
    }

    private func startSteamACFWatcher() {
        let watcher = SteamACFWatcher(directoryURL: steamManager.steamAppsURL)
        watcher.start { [weak self] detected in
            Task { @MainActor in
                await self?.mergeSteamGames(detected)
            }
        }
        self.acfWatcher = watcher
    }

    private func mergeSteamGames(_ detected: [SteamGame]) async {
        steamGames = detected
        isSteamInstalled = steamManager.isSteamInstalled

        let existingAppIDs = Set(games.compactMap(\.steamAppID))
        var changed = false

        for steamGame in detected where !existingAppIDs.contains(steamGame.appID) {
            let rule = await profileService.bestRule(steamAppID: steamGame.appID)
            let requested = rule?.recommendedBackend ?? settings.defaultBackend
            let resolved = environmentBuilder.resolveBackend(
                requested: requested,
                architecture: .unknown,
                runtimeStatus: runtimeStatus
            )
            let entry = GameEntry(
                title: steamGame.name,
                source: .steam,
                prefixName: "steam",
                steamAppID: steamGame.appID,
                architecture: .unknown,
                backend: requested,
                resolvedBackend: resolved,
                environment: rule?.environment ?? [:],
                dllOverrides: rule?.dllOverrides ?? [:],
                launchArguments: rule?.launchArguments ?? [],
                appliedProfileID: rule?.id,
                appliedProfileNotes: rule?.notes,
                sizeOnDiskBytes: steamGame.sizeOnDiskBytes
            )
            games.append(entry)
            changed = true
            appendLog("[STEAM] Auto-detected '\(steamGame.name)' (AppID \(steamGame.appID)).")
        }

        if changed {
            persistGames()
        }
    }

    // MARK: - Helpers

    func saveSettings() {
        try? libraryStore.saveSettings(settings)
    }

    func openInFinder(_ url: URL) {
        NSWorkspace.shared.open(url)
    }

    func appendLog(_ line: String) {
        logs.append(line)
        if logs.count > 500 {
            logs.removeFirst(logs.count - 500)
        }
    }

    private func persistGames() {
        try? libraryStore.saveGames(games)
    }

    private func showBanner(_ message: String, isError: Bool) {
        bannerMessage = message
        bannerIsError = isError
    }

    /// Resolves `default-profiles.json` safely in both packaged `.app` bundles
    /// (where SwiftPM resource bundles live inside `Contents/Resources/`) and `swift run`.
    private static func resolveBundledProfilesURL() -> URL? {
        let bundleName = "DruNkAfoNwiNe_DruNkAfoNwiNeApp.bundle"
        let candidates: [URL?] = [
            Bundle.main.resourceURL?.appendingPathComponent(bundleName),
            Bundle.main.bundleURL.appendingPathComponent(bundleName)
        ]

        for case let candidateURL? in candidates {
            if let resourceBundle = Bundle(url: candidateURL),
               let url = resourceBundle.url(forResource: "default-profiles", withExtension: "json") {
                return url
            }
        }

        if let direct = Bundle.main.url(forResource: "default-profiles", withExtension: "json") {
            return direct
        }

        // Only consult SwiftPM's generated Bundle.module outside a standalone .app bundle.
        if Bundle.main.bundleURL.pathExtension != "app" {
            return Bundle.module.url(forResource: "default-profiles", withExtension: "json")
        }

        return nil
    }
}

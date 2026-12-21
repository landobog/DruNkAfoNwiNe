import Foundation

public enum GameSource: String, Codable, Sendable {
    case standalone
    case installer
    case steam
}

/// Represents a single game or installer entry managed by DruNkAfoNwiNe.
public struct GameEntry: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var title: String
    public var source: GameSource
    public var executablePath: String?
    public var workingDirectoryPath: String?
    public var prefixName: String
    public var steamAppID: String?
    public var architecture: PEArchitecture
    public var backend: GraphicsBackend
    public var resolvedBackend: GraphicsBackend
    public var environment: [String: String]
    public var dllOverrides: [String: String]
    public var launchArguments: [String]
    public var appliedProfileID: String?
    public var appliedProfileNotes: String?
    public var shortcutAppPath: String?
    public var sizeOnDiskBytes: Int64?
    public var addedAt: Date
    public var lastPlayedAt: Date?

    public init(
        id: UUID = UUID(),
        title: String,
        source: GameSource,
        executablePath: String? = nil,
        workingDirectoryPath: String? = nil,
        prefixName: String = "default",
        steamAppID: String? = nil,
        architecture: PEArchitecture = .unknown,
        backend: GraphicsBackend = .auto,
        resolvedBackend: GraphicsBackend = .wined3d,
        environment: [String: String] = [:],
        dllOverrides: [String: String] = [:],
        launchArguments: [String] = [],
        appliedProfileID: String? = nil,
        appliedProfileNotes: String? = nil,
        shortcutAppPath: String? = nil,
        sizeOnDiskBytes: Int64? = nil,
        addedAt: Date = Date(),
        lastPlayedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.source = source
        self.executablePath = executablePath
        self.workingDirectoryPath = workingDirectoryPath
        self.prefixName = prefixName
        self.steamAppID = steamAppID
        self.architecture = architecture
        self.backend = backend
        self.resolvedBackend = resolvedBackend
        self.environment = environment
        self.dllOverrides = dllOverrides
        self.launchArguments = launchArguments
        self.appliedProfileID = appliedProfileID
        self.appliedProfileNotes = appliedProfileNotes
        self.shortcutAppPath = shortcutAppPath
        self.sizeOnDiskBytes = sizeOnDiskBytes
        self.addedAt = addedAt
        self.lastPlayedAt = lastPlayedAt
    }

    public var isSteamGame: Bool { source == .steam && steamAppID != nil }
}

/// Persisted user settings for DruNkAfoNwiNe.
public struct AppSettings: Codable, Equatable, Sendable {
    public var defaultBackend: GraphicsBackend
    public var cloudProfilesURLString: String
    public var customManifestURLString: String
    public var enableHUD: Bool
    public var enableAutoCloudProfiles: Bool
    public var enableSteamBackgroundMode: Bool
    public var autoCheckForUpdates: Bool

    public init(
        defaultBackend: GraphicsBackend = .auto,
        cloudProfilesURLString: String = "",
        customManifestURLString: String = "",
        enableHUD: Bool = false,
        enableAutoCloudProfiles: Bool = true,
        enableSteamBackgroundMode: Bool = true,
        autoCheckForUpdates: Bool = true
    ) {
        self.defaultBackend = defaultBackend
        self.cloudProfilesURLString = cloudProfilesURLString
        self.customManifestURLString = customManifestURLString
        self.enableHUD = enableHUD
        self.enableAutoCloudProfiles = enableAutoCloudProfiles
        self.enableSteamBackgroundMode = enableSteamBackgroundMode
        self.autoCheckForUpdates = autoCheckForUpdates
    }
}

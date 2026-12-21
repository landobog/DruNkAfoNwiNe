import Foundation

/// Schema for cloud or bundled compatibility rule databases.
public struct CompatibilityDatabase: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let updatedAt: String
    public let rules: [CompatibilityRule]

    public init(schemaVersion: Int = 1, updatedAt: String = "", rules: [CompatibilityRule]) {
        self.schemaVersion = schemaVersion
        self.updatedAt = updatedAt
        self.rules = rules
    }
}

public struct CompatibilityMatch: Codable, Equatable, Sendable {
    public let executableNames: [String]?
    public let steamAppIDs: [String]?
    public let fileNameRegex: String?
    public let architecture: PEArchitecture?

    public init(
        executableNames: [String]? = nil,
        steamAppIDs: [String]? = nil,
        fileNameRegex: String? = nil,
        architecture: PEArchitecture? = nil
    ) {
        self.executableNames = executableNames
        self.steamAppIDs = steamAppIDs
        self.fileNameRegex = fileNameRegex
        self.architecture = architecture
    }
}

public struct CompatibilityRule: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let displayName: String
    public let match: CompatibilityMatch
    public let recommendedBackend: GraphicsBackend
    public let environment: [String: String]
    public let launchArguments: [String]
    public let dllOverrides: [String: String]
    public let notes: String?

    public init(
        id: String,
        displayName: String,
        match: CompatibilityMatch,
        recommendedBackend: GraphicsBackend,
        environment: [String: String] = [:],
        launchArguments: [String] = [],
        dllOverrides: [String: String] = [:],
        notes: String? = nil
    ) {
        self.id = id
        self.displayName = displayName
        self.match = match
        self.recommendedBackend = recommendedBackend
        self.environment = environment
        self.launchArguments = launchArguments
        self.dllOverrides = dllOverrides
        self.notes = notes
    }
}

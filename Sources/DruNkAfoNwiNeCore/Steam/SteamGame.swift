import Foundation

/// Parsed metadata from a Steam `appmanifest_<AppID>.acf` file.
public struct SteamGame: Codable, Identifiable, Equatable, Sendable {
    public let appID: String
    public let name: String
    public let installDir: String
    public let sizeOnDiskBytes: Int64
    public let stateFlags: Int
    public let lastUpdated: Date?
    public let manifestURL: URL?

    public var id: String { appID }

    /// Bit 4 (value 4) in Steam's `StateFlags` indicates a fully installed title.
    public var isFullyInstalled: Bool {
        (stateFlags & 4) != 0
    }

    public init(
        appID: String,
        name: String,
        installDir: String,
        sizeOnDiskBytes: Int64 = 0,
        stateFlags: Int = 0,
        lastUpdated: Date? = nil,
        manifestURL: URL? = nil
    ) {
        self.appID = appID
        self.name = name
        self.installDir = installDir
        self.sizeOnDiskBytes = sizeOnDiskBytes
        self.stateFlags = stateFlags
        self.lastUpdated = lastUpdated
        self.manifestURL = manifestURL
    }
}

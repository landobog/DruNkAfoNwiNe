import Foundation

/// Describes a downloadable runtime component (Wine-WOW64, DXVK-macOS, or DXMT).
public struct EngineAsset: Codable, Equatable, Sendable {
    public let id: String
    public let displayName: String
    public let version: String
    public let downloadURL: URL
    /// Optional hex-encoded SHA-256 digest. When provided, `BootstrapManager` enforces exact match.
    public let sha256: String?
    public let archiveFileName: String

    public init(
        id: String,
        displayName: String,
        version: String,
        downloadURL: URL,
        sha256: String? = nil,
        archiveFileName: String
    ) {
        self.id = id
        self.displayName = displayName
        self.version = version
        self.downloadURL = downloadURL
        self.sha256 = sha256
        self.archiveFileName = archiveFileName
    }
}

/// Complete manifest of runtime payloads managed by `BootstrapManager`.
public struct EngineManifest: Codable, Equatable, Sendable {
    public let wine: EngineAsset
    public let dxvk: EngineAsset?
    public let dxmt: EngineAsset?
    public let fetchedAt: Date

    public init(
        wine: EngineAsset,
        dxvk: EngineAsset? = nil,
        dxmt: EngineAsset? = nil,
        fetchedAt: Date = Date()
    ) {
        self.wine = wine
        self.dxvk = dxvk
        self.dxmt = dxmt
        self.fetchedAt = fetchedAt
    }
}

/// Live status reported by `BootstrapManager` during zero-touch onboarding.
public enum BootstrapStage: String, Equatable, Sendable {
    case idle
    case checkingLocalRuntime
    case discoveringReleases
    case downloadingWine
    case verifyingWine
    case extractingWine
    case downloadingDXVK
    case verifyingDXVK
    case extractingDXVK
    case downloadingDXMT
    case verifyingDXMT
    case extractingDXMT
    case ready
    case failed

    public var title: String {
        switch self {
        case .idle: return "Waiting"
        case .checkingLocalRuntime: return "Inspecting Local Engine"
        case .discoveringReleases: return "Resolving Latest Releases"
        case .downloadingWine: return "Downloading Wine-WOW64"
        case .verifyingWine: return "Verifying Wine-WOW64"
        case .extractingWine: return "Extracting Wine-WOW64"
        case .downloadingDXVK: return "Downloading DXVK-macOS"
        case .verifyingDXVK: return "Verifying DXVK-macOS"
        case .extractingDXVK: return "Extracting DXVK-macOS"
        case .downloadingDXMT: return "Downloading DXMT"
        case .verifyingDXMT: return "Verifying DXMT"
        case .extractingDXMT: return "Extracting DXMT"
        case .ready: return "Engine Ready"
        case .failed: return "Bootstrap Failed"
        }
    }
}

public struct BootstrapProgress: Equatable, Sendable {
    public let stage: BootstrapStage
    public let fractionCompleted: Double
    public let message: String

    public init(stage: BootstrapStage, fractionCompleted: Double, message: String) {
        self.stage = stage
        self.fractionCompleted = min(max(fractionCompleted, 0), 1)
        self.message = message
    }
}

/// Summary of the currently installed Wine/DXVK/DXMT binaries on disk.
public struct RuntimeStatus: Equatable, Sendable {
    public let isReady: Bool
    public let wineBinaryURL: URL?
    public let wineserverBinaryURL: URL?
    public let wineVersion: String?
    public let dxvkInstalled: Bool
    public let dxvkVersion: String?
    public let dxmtInstalled: Bool
    public let dxmtVersion: String?
    public let d3dmetalAvailable: Bool

    public init(
        isReady: Bool,
        wineBinaryURL: URL? = nil,
        wineserverBinaryURL: URL? = nil,
        wineVersion: String? = nil,
        dxvkInstalled: Bool = false,
        dxvkVersion: String? = nil,
        dxmtInstalled: Bool = false,
        dxmtVersion: String? = nil,
        d3dmetalAvailable: Bool = false
    ) {
        self.isReady = isReady
        self.wineBinaryURL = wineBinaryURL
        self.wineserverBinaryURL = wineserverBinaryURL
        self.wineVersion = wineVersion
        self.dxvkInstalled = dxvkInstalled
        self.dxvkVersion = dxvkVersion
        self.dxmtInstalled = dxmtInstalled
        self.dxmtVersion = dxmtVersion
        self.d3dmetalAvailable = d3dmetalAvailable
    }

    public static let notInstalled = RuntimeStatus(isReady: false)
}

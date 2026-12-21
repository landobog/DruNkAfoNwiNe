import Foundation

/// Architecture parsed from a Windows PE/COFF header.
public enum PEArchitecture: String, Codable, Sendable {
    case x86
    case x64
    case arm64
    case unknown

    public var displayName: String {
        switch self {
        case .x86: return "32-bit (x86 / WOW64)"
        case .x64: return "64-bit (x86_64)"
        case .arm64: return "ARM64"
        case .unknown: return "Unknown"
        }
    }

    public var is32Bit: Bool { self == .x86 }
}

/// PE subsystem type distinguishing GUI applications from console tools.
public enum PESubsystem: String, Codable, Sendable {
    case windowsGUI
    case windowsCUI
    case other
}

/// High-level classification of a dropped `.exe` file.
public enum ExecutableKind: String, Codable, Sendable {
    case installer
    case standaloneGame
    case steamClient
    case unknown
}

/// Result returned by `ExecutableInspector` when a user drops an executable into the app.
public struct ExecutableInspection: Codable, Equatable, Sendable {
    public let url: URL
    public let fileName: String
    public let suggestedTitle: String
    public let fileSizeBytes: Int64
    public let isValidPE: Bool
    public let architecture: PEArchitecture
    public let subsystem: PESubsystem
    public let kind: ExecutableKind
    public let detectedInstallerSignature: String?
    public let confidence: Double

    public init(
        url: URL,
        fileName: String,
        suggestedTitle: String,
        fileSizeBytes: Int64,
        isValidPE: Bool,
        architecture: PEArchitecture,
        subsystem: PESubsystem,
        kind: ExecutableKind,
        detectedInstallerSignature: String?,
        confidence: Double
    ) {
        self.url = url
        self.fileName = fileName
        self.suggestedTitle = suggestedTitle
        self.fileSizeBytes = fileSizeBytes
        self.isValidPE = isValidPE
        self.architecture = architecture
        self.subsystem = subsystem
        self.kind = kind
        self.detectedInstallerSignature = detectedInstallerSignature
        self.confidence = confidence
    }
}

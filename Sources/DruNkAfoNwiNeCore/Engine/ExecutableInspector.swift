import Foundation

/// Parses Windows PE/COFF headers and detects common installer frameworks so
/// dropped `.exe` files are classified automatically without user input.
public struct ExecutableInspector: Sendable {
    private static let dosMagic: UInt16 = 0x5A4D       // "MZ"
    private static let peSignature: UInt32 = 0x00004550 // "PE\0\0"
    private static let pe32Magic: UInt16 = 0x010B
    private static let pe32PlusMagic: UInt16 = 0x020B

    private static let machineI386: UInt16 = 0x014C
    private static let machineAMD64: UInt16 = 0x8664
    private static let machineARM64: UInt16 = 0xAA64

    private static let installerFileNameTokens: [String] = [
        "setup", "install", "installer", "unins", "redist", "vcredist", "dxsetup", "bootstrapper"
    ]

    private static let installerSignatures: [(marker: String, label: String)] = [
        ("Inno Setup", "Inno Setup"),
        ("NullsoftInst", "NSIS"),
        ("Nullsoft Install System", "NSIS"),
        ("InstallShield", "InstallShield"),
        ("WiX Toolset", "WiX Burn"),
        ("Advanced Installer", "Advanced Installer")
    ]

    public init() {}

    public func inspect(fileURL: URL) throws -> ExecutableInspection {
        let attributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
        let fileSize = (attributes[.size] as? NSNumber)?.int64Value ?? 0

        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }

        let headerData = (try handle.read(upToCount: 4096)) ?? Data()
        let parsed = parsePEHeader(from: headerData)

        // Scan up to the first 4 MiB for embedded installer markers.
        var scanData = headerData
        if fileSize > 4096 {
            let remainingLimit = min(Int(fileSize - 4096), 4 * 1024 * 1024 - 4096)
            if let more = try handle.read(upToCount: remainingLimit) {
                scanData.append(more)
            }
        }

        let fileName = fileURL.lastPathComponent
        let lowerName = fileName.lowercased()
        let detectedSignature = detectInstallerSignature(in: scanData)

        let kind: ExecutableKind
        let confidence: Double

        if lowerName == "steam.exe" {
            kind = .steamClient
            confidence = 0.99
        } else if lowerName == "steamsetup.exe" {
            kind = .installer
            confidence = 0.99
        } else if detectedSignature != nil {
            kind = .installer
            confidence = 0.94
        } else if Self.installerFileNameTokens.contains(where: { lowerName.contains($0) }) {
            kind = .installer
            confidence = 0.78
        } else if parsed.isValidPE {
            kind = .standaloneGame
            confidence = 0.85
        } else {
            kind = .unknown
            confidence = 0.20
        }

        return ExecutableInspection(
            url: fileURL,
            fileName: fileName,
            suggestedTitle: Self.deriveDisplayTitle(from: fileName),
            fileSizeBytes: fileSize,
            isValidPE: parsed.isValidPE,
            architecture: parsed.architecture,
            subsystem: parsed.subsystem,
            kind: kind,
            detectedInstallerSignature: detectedSignature,
            confidence: confidence
        )
    }

    /// Parses PE/COFF metadata directly from an in-memory byte buffer (also unit-testable).
    public func parsePEHeader(from data: Data) -> (isValidPE: Bool, architecture: PEArchitecture, subsystem: PESubsystem) {
        guard data.count >= 64 else {
            return (false, .unknown, .other)
        }
        guard readUInt16LE(from: data, at: 0) == Self.dosMagic else {
            return (false, .unknown, .other)
        }

        let peOffset = Int(readUInt32LE(from: data, at: 0x3C))
        guard peOffset >= 0, peOffset + 24 <= data.count else {
            return (false, .unknown, .other)
        }
        guard readUInt32LE(from: data, at: peOffset) == Self.peSignature else {
            return (false, .unknown, .other)
        }

        let machine = readUInt16LE(from: data, at: peOffset + 4)
        let optionalHeaderSize = Int(readUInt16LE(from: data, at: peOffset + 20))
        let optionalHeaderOffset = peOffset + 24

        let architecture: PEArchitecture
        switch machine {
        case Self.machineI386: architecture = .x86
        case Self.machineAMD64: architecture = .x64
        case Self.machineARM64: architecture = .arm64
        default: architecture = .unknown
        }

        var subsystem: PESubsystem = .other
        if optionalHeaderSize >= 70, optionalHeaderOffset + 70 <= data.count {
            let magic = readUInt16LE(from: data, at: optionalHeaderOffset)
            if magic == Self.pe32Magic || magic == Self.pe32PlusMagic {
                let rawSubsystem = readUInt16LE(from: data, at: optionalHeaderOffset + 68)
                switch rawSubsystem {
                case 2: subsystem = .windowsGUI
                case 3: subsystem = .windowsCUI
                default: subsystem = .other
                }
            }
        }

        return (true, architecture, subsystem)
    }

    private func detectInstallerSignature(in data: Data) -> String? {
        for entry in Self.installerSignatures {
            if let needle = entry.marker.data(using: .utf8), data.range(of: needle) != nil {
                return entry.label
            }
            if let utf16Needle = entry.marker.data(using: .utf16LittleEndian), data.range(of: utf16Needle) != nil {
                return entry.label
            }
        }
        return nil
    }

    public static func deriveDisplayTitle(from fileName: String) -> String {
        let base = (fileName as NSString).deletingPathExtension
        let spaced = base
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: ".", with: " ")
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let cleaned = spaced
            .replacingOccurrences(of: "(?i)\\b(setup|install|installer|win32|win64|x86|x64)\\b", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return (cleaned.isEmpty ? spaced : cleaned).capitalized
    }

    private func readUInt16LE(from data: Data, at offset: Int) -> UInt16 {
        let lo = UInt16(data[data.startIndex + offset])
        let hi = UInt16(data[data.startIndex + offset + 1]) << 8
        return lo | hi
    }

    private func readUInt32LE(from data: Data, at offset: Int) -> UInt32 {
        let b0 = UInt32(data[data.startIndex + offset])
        let b1 = UInt32(data[data.startIndex + offset + 1]) << 8
        let b2 = UInt32(data[data.startIndex + offset + 2]) << 16
        let b3 = UInt32(data[data.startIndex + offset + 3]) << 24
        return b0 | b1 | b2 | b3
    }
}

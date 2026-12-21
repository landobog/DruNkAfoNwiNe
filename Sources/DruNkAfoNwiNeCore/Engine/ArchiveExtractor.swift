import Foundation

public enum ArchiveExtractorError: LocalizedError, Sendable {
    case unsupportedArchiveFormat(String)
    case extractionFailed(exitCode: Int32, stderr: String)

    public var errorDescription: String? {
        switch self {
        case .unsupportedArchiveFormat(let name):
            return "Unsupported archive format for \(name)."
        case .extractionFailed(let code, let stderr):
            return "Archive extraction failed with exit code \(code): \(stderr)"
        }
    }
}

/// Safely extracts downloaded `.tar.xz`, `.tar.gz`, `.tgz`, and `.zip` runtime archives.
public struct ArchiveExtractor: Sendable {
    public init() {}

    public func extract(archiveURL: URL, to destinationDirectory: URL) throws {
        let fm = FileManager.default
        if fm.fileExists(atPath: destinationDirectory.path) {
            try fm.removeItem(at: destinationDirectory)
        }
        try fm.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)

        let lowerName = archiveURL.lastPathComponent.lowercased()
        let executable: String
        let arguments: [String]

        if lowerName.hasSuffix(".tar.xz") || lowerName.hasSuffix(".txz") {
            executable = "/usr/bin/tar"
            arguments = ["-xJf", archiveURL.path, "-C", destinationDirectory.path]
        } else if lowerName.hasSuffix(".tar.gz") || lowerName.hasSuffix(".tgz") {
            executable = "/usr/bin/tar"
            arguments = ["-xzf", archiveURL.path, "-C", destinationDirectory.path]
        } else if lowerName.hasSuffix(".zip") {
            #if os(macOS)
            executable = "/usr/bin/ditto"
            arguments = ["-x", "-k", archiveURL.path, destinationDirectory.path]
            #else
            executable = "/usr/bin/unzip"
            arguments = ["-o", archiveURL.path, "-d", destinationDirectory.path]
            #endif
        } else {
            throw ArchiveExtractorError.unsupportedArchiveFormat(archiveURL.lastPathComponent)
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments

        let stderrPipe = Pipe()
        process.standardError = stderrPipe
        process.standardOutput = Pipe()

        try process.run()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            let errData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
            let errText = String(decoding: errData, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            throw ArchiveExtractorError.extractionFailed(exitCode: process.terminationStatus, stderr: errText)
        }
    }
}

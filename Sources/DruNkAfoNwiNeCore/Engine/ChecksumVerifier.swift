import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif

public enum ChecksumError: LocalizedError, Sendable {
    case mismatch(expected: String, actual: String)
    case cryptoUnavailable

    public var errorDescription: String? {
        switch self {
        case .mismatch(let expected, let actual):
            return "SHA-256 verification failed (expected \(expected), got \(actual))."
        case .cryptoUnavailable:
            return "SHA-256 verification requires CryptoKit on macOS."
        }
    }
}

/// Streaming SHA-256 file verifier used by `BootstrapManager` before extracting archives.
public enum ChecksumVerifier {
    public static func sha256Hex(for fileURL: URL, chunkSize: Int = 1_048_576) throws -> String {
        #if canImport(CryptoKit)
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }

        var hasher = SHA256()
        while autoreleasepool(invoking: {
            let chunk = try? handle.read(upToCount: chunkSize)
            if let chunk, !chunk.isEmpty {
                hasher.update(data: chunk)
                return true
            }
            return false
        }) {}

        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
        #else
        throw ChecksumError.cryptoUnavailable
        #endif
    }

    /// Normalizes digest strings such as GitHub's `"sha256:<hex>"` and enforces equality.
    public static func verify(fileURL: URL, expectedSHA256: String) throws {
        let normalizedExpected = normalizeDigest(expectedSHA256)
        let actual = try sha256Hex(for: fileURL)
        guard actual.caseInsensitiveCompare(normalizedExpected) == .orderedSame else {
            throw ChecksumError.mismatch(expected: normalizedExpected, actual: actual)
        }
    }

    public static func normalizeDigest(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if trimmed.hasPrefix("sha256:") {
            return String(trimmed.dropFirst("sha256:".count))
        }
        return trimmed
    }
}

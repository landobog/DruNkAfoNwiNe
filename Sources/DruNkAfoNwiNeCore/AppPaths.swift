import Foundation

/// Central filesystem layout for DruNkAfoNwiNe runtime payloads, prefixes, caches, and logs.
///
/// Mirrors the specification directory:
/// `~/Library/Application Support/DruNkAfoNwiNe`
public struct AppPaths: Sendable, Equatable {
    public let baseDirectory: URL
    public let cachesDirectory: URL
    public let applicationsDirectory: URL

    public init(
        baseDirectory: URL? = nil,
        cachesDirectory: URL? = nil,
        applicationsDirectory: URL? = nil
    ) {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser

        if let baseDirectory {
            self.baseDirectory = baseDirectory
        } else {
            let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? home.appendingPathComponent("Library/Application Support", isDirectory: true)
            self.baseDirectory = appSupport.appendingPathComponent("DruNkAfoNwiNe", isDirectory: true)
        }

        if let cachesDirectory {
            self.cachesDirectory = cachesDirectory
        } else {
            let caches = fm.urls(for: .cachesDirectory, in: .userDomainMask).first
                ?? home.appendingPathComponent("Library/Caches", isDirectory: true)
            self.cachesDirectory = caches.appendingPathComponent("DruNkAfoNwiNe", isDirectory: true)
        }

        self.applicationsDirectory = applicationsDirectory
            ?? home.appendingPathComponent("Applications", isDirectory: true)
    }

    // MARK: - Subdirectories

    public var runtimesDirectory: URL { baseDirectory.appendingPathComponent("Runtimes", isDirectory: true) }
    public var wineDirectory: URL { runtimesDirectory.appendingPathComponent("wine-wow64", isDirectory: true) }
    public var dxvkDirectory: URL { runtimesDirectory.appendingPathComponent("dxvk-macos", isDirectory: true) }
    public var dxmtDirectory: URL { runtimesDirectory.appendingPathComponent("dxmt", isDirectory: true) }

    public var prefixesDirectory: URL { baseDirectory.appendingPathComponent("Prefixes", isDirectory: true) }
    public var defaultPrefixURL: URL { prefixesDirectory.appendingPathComponent("default", isDirectory: true) }
    public var steamPrefixURL: URL { prefixesDirectory.appendingPathComponent("steam", isDirectory: true) }

    public var logsDirectory: URL { baseDirectory.appendingPathComponent("Logs", isDirectory: true) }
    public var backupsDirectory: URL { baseDirectory.appendingPathComponent("Backups", isDirectory: true) }
    public var manifestsDirectory: URL { baseDirectory.appendingPathComponent("Manifests", isDirectory: true) }
    public var downloadsDirectory: URL { cachesDirectory.appendingPathComponent("Downloads", isDirectory: true) }
    public var shaderCacheDirectory: URL { cachesDirectory.appendingPathComponent("ShaderCache", isDirectory: true) }

    // MARK: - Key Files

    public var libraryJSONURL: URL { baseDirectory.appendingPathComponent("library.json") }
    public var settingsJSONURL: URL { baseDirectory.appendingPathComponent("settings.json") }
    public var installedManifestURL: URL { manifestsDirectory.appendingPathComponent("installed-runtime.json") }
    public var cachedProfilesURL: URL { manifestsDirectory.appendingPathComponent("cloud-profiles.json") }
    public var steamInstallerURL: URL { downloadsDirectory.appendingPathComponent("SteamSetup.exe") }

    // MARK: - Prefix Helpers

    public func prefixURL(named name: String) -> URL {
        let sanitized = Self.sanitizeDirectoryName(name)
        return prefixesDirectory.appendingPathComponent(sanitized, isDirectory: true)
    }

    public func steamAppsDirectory(in prefixURL: URL) -> URL {
        prefixURL
            .appendingPathComponent("drive_c", isDirectory: true)
            .appendingPathComponent("Program Files (x86)", isDirectory: true)
            .appendingPathComponent("Steam", isDirectory: true)
            .appendingPathComponent("steamapps", isDirectory: true)
    }

    public func steamExecutableURL(in prefixURL: URL) -> URL {
        prefixURL
            .appendingPathComponent("drive_c", isDirectory: true)
            .appendingPathComponent("Program Files (x86)", isDirectory: true)
            .appendingPathComponent("Steam", isDirectory: true)
            .appendingPathComponent("steam.exe")
    }

    /// Creates all required base directories if they do not exist.
    public func ensureDirectoriesExist(fileManager: FileManager = .default) throws {
        let directories = [
            baseDirectory,
            runtimesDirectory,
            wineDirectory,
            dxvkDirectory,
            dxmtDirectory,
            prefixesDirectory,
            logsDirectory,
            backupsDirectory,
            manifestsDirectory,
            cachesDirectory,
            downloadsDirectory,
            shaderCacheDirectory
        ]
        for dir in directories {
            try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }

    public static func sanitizeDirectoryName(_ raw: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let mapped = raw.lowercased().unicodeScalars.map { scalar -> Character in
            allowed.contains(scalar) ? Character(scalar) : "-"
        }
        let collapsed = String(mapped)
            .replacingOccurrences(of: "--+", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        return collapsed.isEmpty ? "default" : collapsed
    }
}

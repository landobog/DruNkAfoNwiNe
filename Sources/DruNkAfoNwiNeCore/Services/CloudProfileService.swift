import Foundation

/// Fetches and evaluates compatibility rule databases to automatically pick
/// DXVK vs DXMT vs D3DMetal vs WineD3D parameters when a game is imported.
public actor CloudProfileService {
    private let paths: AppPaths
    private let session: URLSession
    private var database: CompatibilityDatabase

    public init(
        paths: AppPaths,
        session: URLSession = .shared,
        bundledDatabaseURL: URL? = nil
    ) {
        self.paths = paths
        self.session = session
        self.database = Self.loadInitialDatabase(paths: paths, bundledDatabaseURL: bundledDatabaseURL)
    }

    public func currentDatabase() -> CompatibilityDatabase {
        database
    }

    /// Replaces the in-memory database (useful for testing or custom imports).
    public func loadDatabase(_ database: CompatibilityDatabase) {
        self.database = database
    }

    /// Attempts to refresh the rule database from a remote JSON endpoint, caching it on disk.
    @discardableResult
    public func refresh(from remoteURL: URL) async throws -> CompatibilityDatabase {
        let (data, response) = try await session.data(from: remoteURL)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let decoded = try JSONDecoder().decode(CompatibilityDatabase.self, from: data)
        try FileManager.default.createDirectory(at: paths.manifestsDirectory, withIntermediateDirectories: true)
        try data.write(to: paths.cachedProfilesURL, options: .atomic)
        self.database = decoded
        return decoded
    }

    /// Matches the most specific rule for an executable or Steam AppID.
    /// Priority: Steam AppID -> Exact executable name -> Filename regex -> Architecture default.
    public func bestRule(
        executableName: String? = nil,
        steamAppID: String? = nil,
        architecture: PEArchitecture = .unknown
    ) -> CompatibilityRule? {
        let lowerExe = executableName?.lowercased()

        // 1. Exact Steam AppID match
        if let appID = steamAppID, !appID.isEmpty {
            if let rule = database.rules.first(where: { $0.match.steamAppIDs?.contains(appID) == true }) {
                return rule
            }
        }

        // 2. Exact executable name match
        if let lowerExe, !lowerExe.isEmpty {
            if let rule = database.rules.first(where: {
                $0.match.executableNames?.contains(where: { $0.lowercased() == lowerExe }) == true
            }) {
                return rule
            }
        }

        // 3. Regex match on executable name
        if let lowerExe, !lowerExe.isEmpty {
            for rule in database.rules {
                guard let pattern = rule.match.fileNameRegex,
                      let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
                    continue
                }
                let range = NSRange(lowerExe.startIndex..., in: lowerExe)
                if regex.firstMatch(in: lowerExe, range: range) != nil {
                    return rule
                }
            }
        }

        // 4. Architecture fallback rule (only rules that specify architecture and no narrower selectors)
        if architecture != .unknown {
            if let rule = database.rules.first(where: {
                $0.match.architecture == architecture &&
                ($0.match.executableNames?.isEmpty ?? true) &&
                ($0.match.steamAppIDs?.isEmpty ?? true) &&
                $0.match.fileNameRegex == nil
            }) {
                return rule
            }
        }

        return nil
    }

    private static func loadInitialDatabase(paths: AppPaths, bundledDatabaseURL: URL?) -> CompatibilityDatabase {
        if let cachedData = try? Data(contentsOf: paths.cachedProfilesURL),
           let cached = try? JSONDecoder().decode(CompatibilityDatabase.self, from: cachedData) {
            return cached
        }
        if let bundledDatabaseURL,
           let bundledData = try? Data(contentsOf: bundledDatabaseURL),
           let bundled = try? JSONDecoder().decode(CompatibilityDatabase.self, from: bundledData) {
            return bundled
        }
        return CompatibilityDatabase(rules: [])
    }
}

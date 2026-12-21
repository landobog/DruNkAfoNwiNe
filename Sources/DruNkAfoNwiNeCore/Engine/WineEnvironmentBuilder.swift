import Foundation

/// Constructs the process environment dictionary for Wine-WOW64, DXVK-macOS, DXMT, D3DMetal, and Steam.
public struct WineEnvironmentBuilder: Sendable {
    public let paths: AppPaths

    public init(paths: AppPaths) {
        self.paths = paths
    }

    public func buildEnvironment(
        baseEnvironment: [String: String] = ProcessInfo.processInfo.environment,
        prefixURL: URL,
        backend: GraphicsBackend,
        dllOverrides: [String: String] = [:],
        extraEnvironment: [String: String] = [:],
        enableHUD: Bool = false,
        executableName: String? = nil
    ) -> [String: String] {
        var env = baseEnvironment
        env["WINEPREFIX"] = prefixURL.path
        env["WINEARCH"] = "win64" // WOW64 handles both 32-bit and 64-bit Windows apps in a 64-bit prefix.
        env["WINEDEBUG"] = extraEnvironment["WINEDEBUG"] ?? "-all"

        // Merge backend defaults with per-game overrides into WINEDLLOVERRIDES.
        var mergedOverrides = backend.defaultDLLOverrides
        for (dll, mode) in dllOverrides {
            mergedOverrides[dll.lowercased()] = mode
        }
        if !mergedOverrides.isEmpty {
            let overrideValue = mergedOverrides
                .sorted { $0.key < $1.key }
                .map { "\($0.key)=\($0.value)" }
                .joined(separator: ";")
            env["WINEDLLOVERRIDES"] = overrideValue
        }

        // Backend-specific cache & performance defaults.
        switch backend {
        case .dxvk:
            let cacheDir = paths.shaderCacheDirectory.appendingPathComponent("dxvk", isDirectory: true)
            env["DXVK_STATE_CACHE"] = "1"
            env["DXVK_STATE_CACHE_PATH"] = cacheDir.path
            env["MVK_CONFIG_SYNCHRONOUS_QUEUE_SUBMITS"] = "0"
            if enableHUD {
                env["DXVK_HUD"] = "fps,compiler"
            }
        case .dxmt:
            let cacheDir = paths.shaderCacheDirectory.appendingPathComponent("dxmt", isDirectory: true)
            env["DXMT_SHADER_CACHE"] = "1"
            env["DXMT_SHADER_CACHE_PATH"] = cacheDir.path
            env["DXMT_LOG_LEVEL"] = extraEnvironment["DXMT_LOG_LEVEL"] ?? "none"
            if enableHUD {
                env["MTL_HUD_ENABLED"] = "1"
            }
        case .d3dmetal:
            if enableHUD {
                env["MTL_HUD_ENABLED"] = "1"
            }
        case .wined3d, .auto:
            break
        }

        // Apply caller/profile overrides last so cloud rules always win.
        for (key, value) in extraEnvironment where key != "WINEDLLOVERRIDES" {
            env[key] = value
        }

        if let executableName {
            env["DXVK_LOG_PATH"] = paths.logsDirectory.appendingPathComponent(executableName).path
        }

        return env
    }

    /// Resolves `.auto` to a concrete backend based on architecture and installed runtimes.
    public func resolveBackend(
        requested: GraphicsBackend,
        architecture: PEArchitecture,
        runtimeStatus: RuntimeStatus
    ) -> GraphicsBackend {
        guard requested == .auto else { return requested }

        // Gcenx DXVK-macOS and DXMT primarily target 64-bit D3D10/11; 32-bit titles default to WineD3D.
        if architecture == .x86 {
            return .wined3d
        }
        if runtimeStatus.dxmtInstalled {
            return .dxmt
        }
        if runtimeStatus.dxvkInstalled {
            return .dxvk
        }
        if runtimeStatus.d3dmetalAvailable {
            return .d3dmetal
        }
        return .wined3d
    }
}

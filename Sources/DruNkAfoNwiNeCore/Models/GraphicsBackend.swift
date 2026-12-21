import Foundation

/// Graphics translation backend selectable globally or per game via cloud config profiles.
public enum GraphicsBackend: String, Codable, CaseIterable, Identifiable, Sendable {
    case auto
    case dxvk
    case dxmt
    case d3dmetal
    case wined3d

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .auto: return "Auto (Recommended)"
        case .dxvk: return "DXVK-macOS + MoltenVK"
        case .dxmt: return "DXMT (Direct to Metal)"
        case .d3dmetal: return "D3DMetal (GPTK)"
        case .wined3d: return "WineD3D (Legacy D3D9/32-bit)"
        }
    }

    public var shortLabel: String {
        switch self {
        case .auto: return "AUTO"
        case .dxvk: return "DXVK"
        case .dxmt: return "DXMT"
        case .d3dmetal: return "D3DMetal"
        case .wined3d: return "WineD3D"
        }
    }

    public var description: String {
        switch self {
        case .auto:
            return "Selects the optimal backend automatically from cloud profiles and PE architecture."
        case .dxvk:
            return "Translates 64-bit Direct3D 10/11 calls to Vulkan via MoltenVK on Apple Metal."
        case .dxmt:
            return "Translates 64-bit Direct3D 10/11 directly to Apple Metal with low overhead."
        case .d3dmetal:
            return "Uses Apple Game Porting Toolkit's D3DMetal layer if present on the system."
        case .wined3d:
            return "Built-in Wine translation layer; best default for legacy 32-bit and Direct3D 9 games."
        }
    }

    /// Standard DLL overrides applied when this backend is active.
    public var defaultDLLOverrides: [String: String] {
        switch self {
        case .dxvk, .dxmt:
            return [
                "dxgi": "n,b",
                "d3d11": "n,b",
                "d3d10core": "n,b"
            ]
        case .d3dmetal:
            return [
                "dxgi": "n,b",
                "d3d11": "n,b",
                "d3d12": "n,b"
            ]
        case .wined3d:
            return [
                "d3d9": "b",
                "d3d10core": "b",
                "d3d11": "b",
                "dxgi": "b"
            ]
        case .auto:
            return [:]
        }
    }
}

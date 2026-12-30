# DruNkAfoNwiNe

An open-source **Swift / SwiftUI macOS application** for Apple Silicon (arm64) that runs 32-bit legacy Windows games and Windows Steam titles without terminal commands, registry editing, or manual Wine configuration.

## Download for macOS (Apple Silicon)

[![Download Latest Release](https://img.shields.io/github/v/release/landobog/DruNkAfoNwiNe?label=Download%20Latest&style=for-the-badge)](https://github.com/landobog/DruNkAfoNwiNe/releases/latest)

**No Xcode or terminal build required:**
1. Click **[Latest Release](https://github.com/landobog/DruNkAfoNwiNe/releases/latest)** (or **Releases** on the right sidebar of this page).
2. Download **`DruNkAfoNwiNe-macOS-arm64.zip`**.
3. Double-click the zip to extract **`DruNkAfoNwiNe.app`**, then drag it into your **Applications** folder.
4. **First launch:** Because this community build is ad-hoc signed (not Apple Developer ID notarized), **Right-click** `DruNkAfoNwiNe.app` → **Open** → **Open**. If macOS still warns that the app is damaged or cannot be verified, run this once in Terminal:
   ```bash
   xattr -cr /Applications/DruNkAfoNwiNe.app
   ```

> **Requirements:** macOS 14.0+ on Apple Silicon (M1 / M2 / M3 / M4). Built & unit-tested automatically on GitHub Actions (`macos-15`, Xcode 16.4 / Swift 6.1.2). Live Wine-WOW64, DXVK-macOS, DXMT, and Steam gameplay still require testing on a physical Mac.

---

## Roadmap Implementation Matrix

| Layer / Phase | Roadmap Requirement | Implementation |
| --- | --- | --- |
| **Frontend UI** | SwiftUI + Glur + Sparkle | `Sources/DruNkAfoNwiNeApp/` (`Glur` public product for progressive blur card headers; `Sparkle` 2 `SPUStandardUpdaterController`) |
| **Translation Runtime** | Wine 9.0+ / 10.0+ (WOW64) | `BootstrapManager` auto-discovers latest `Gcenx/macOS_Wine_builds` WOW64 release assets |
| **Graphics Pipeline** | DXVK-macOS + MoltenVK / DXMT | `BootstrapManager` + `PrefixManager` + `WineEnvironmentBuilder` (`dxvk`, `dxmt`, `d3dmetal`, `wined3d`) |
| **Phase 1: Bootstrap** | Download, verify & extract to `~/Library/Application Support/DruNkAfoNwiNe` | `AppPaths`, `BootstrapManager`, `ChecksumVerifier` (CryptoKit SHA-256), `ArchiveExtractor` |
| **Phase 1: Drag & Drop** | Smart `.exe` detection (installer vs game) | `ExecutableInspector` (PE32/PE32+ header parser + Inno/NSIS/WiX/InstallShield signature detection) + `ContentView` drop overlay |
| **Phase 1: Process Wrapper** | Native Swift `Process()` off the main thread | `WineProcessRunner` actor with async log streaming and task cancellation |
| **Phase 2: Steam Deployment** | One-click Windows Steam tile + CEF flags | `SteamManager` downloads Valve's `SteamSetup.exe` and passes `-no-sandbox -cef-disable-gpu` |
| **Phase 2: ACF Watcher** | `DispatchSourceFileSystemObject` monitoring `steamapps/*.acf` | `SteamACFWatcher` + `VDFParser` recursive-descent Valve KeyValues parser |
| **Phase 2: Direct Launch** | Bypass Steam UI via `wine steam.exe -applaunch <AppID>` | `SteamManager.launchGame(appID:...)` |
| **Phase 3: Cloud Profiles** | Rule database setting DXVK / DXMT / D3DMetal / WineD3D | `CloudProfileService` + bundled `Sources/DruNkAfoNwiNeApp/Resources/default-profiles.json` fallback |
| **Phase 3: Self-Healing** | Single "Repair Game" button | `SelfHealingService` (`wineserver -k` + `pkill`, shader cache flush, registry backup + `wineboot -u`) |
| **Phase 3: Shortcuts** | Native `.app` launchers in `~/Applications` | `ShortcutGenerator` creates POSIX `0755` launcher + `Info.plist` bundle |

---

## Project Layout

```text
DruNkAfoNwiNe/
├── Package.swift                       # SwiftPM manifest (macOS 14+, Glur, Sparkle)
├── Config/Info.plist                   # Bundle metadata & Sparkle 2 appcast/EdDSA keys
├── Sources/
│   ├── DruNkAfoNwiNeCore/              # Pure engine library (no SwiftUI/AppKit UI coupling)
│   └── DruNkAfoNwiNeApp/               # SwiftUI macOS interface
│       └── Resources/
│           └── default-profiles.json   # Bundled fallback compatibility rules
├── Tests/DruNkAfoNwiNeCoreTests/       # XCTest unit tests
└── .github/workflows/macos-build.yml   # GitHub Actions macOS-15 build & test pipeline
```

---

## Building on macOS (Apple Silicon)

```bash
# 1. Open in Xcode (or build from CLI)
open Package.swift

# 2. Resolve, build, and test
swift build -c release
swift test

# 3. Launch the executable directly during development
swift run DruNkAfoNwiNe
```

### Packaging as a `.app` & Sparkle Updates
1. Generate Sparkle EdDSA keys using Sparkle's `./bin/generate_keys`.
2. Update `SUFeedURL` and `SUPublicEDKey` in [`Config/Info.plist`](Config/Info.plist) before archiving.
3. Wrap the built `DruNkAfoNwiNe` binary and `Info.plist` into a signed, notarized macOS `.app` bundle (with Developer ID) if distributing outside local development.

---

## Technical Notes

- **Direct3D 9 / 32-bit defaults:** Upstream `Gcenx/DXVK-macOS` targets 64-bit Direct3D 10/11 over MoltenVK. Accordingly, `WineEnvironmentBuilder.resolveBackend(...)` defaults 32-bit (`x86`) executables to `wined3d` unless overridden by a game profile or user selection.
- **No fabricated checksums:** `BootstrapManager` dynamically resolves the latest GitHub release assets from `Gcenx/macOS_Wine_builds`, `Gcenx/DXVK-macOS`, and `3Shain/dxmt` and verifies SHA-256 digests whenever provided by the GitHub Release API (`digest` field) or a pinned custom manifest JSON.
- **Public Glur API only:** `Package.swift` depends only on the public `Glur` product (not `GlurBackdrop`, which uses private backdrop APIs). `.glur(...)` is applied to SwiftUI-drawn card artwork overlays rather than `ScrollView`.

---

## License

MIT License — see [LICENSE](LICENSE).

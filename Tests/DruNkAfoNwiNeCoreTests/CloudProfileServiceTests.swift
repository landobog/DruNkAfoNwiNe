import XCTest
@testable import DruNkAfoNwiNeCore

final class CloudProfileServiceTests: XCTestCase {
    func testRulePrioritySteamThenExeThenArchitecture() async {
        let paths = AppPaths(baseDirectory: URL(fileURLWithPath: "/tmp/drunkafonwine-profiles-test"))
        let service = CloudProfileService(paths: paths)

        await service.loadDatabase(CompatibilityDatabase(rules: [
            CompatibilityRule(
                id: "arch-x86",
                displayName: "32-bit default",
                match: CompatibilityMatch(architecture: .x86),
                recommendedBackend: .wined3d
            ),
            CompatibilityRule(
                id: "exe-match",
                displayName: "Exe rule",
                match: CompatibilityMatch(executableNames: ["skyrimse.exe"]),
                recommendedBackend: .dxvk
            ),
            CompatibilityRule(
                id: "steam-match",
                displayName: "Steam rule",
                match: CompatibilityMatch(steamAppIDs: ["489830"]),
                recommendedBackend: .dxmt
            )
        ]))

        let steamRule = await service.bestRule(executableName: "skyrimse.exe", steamAppID: "489830", architecture: .x86)
        XCTAssertEqual(steamRule?.id, "steam-match")

        let exeRule = await service.bestRule(executableName: "SkyrimSE.exe", architecture: .x86)
        XCTAssertEqual(exeRule?.id, "exe-match")

        let archRule = await service.bestRule(executableName: "unknown_game.exe", architecture: .x86)
        XCTAssertEqual(archRule?.id, "arch-x86")
    }
}

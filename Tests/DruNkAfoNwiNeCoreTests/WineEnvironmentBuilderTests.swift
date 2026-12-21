import XCTest
@testable import DruNkAfoNwiNeCore

final class WineEnvironmentBuilderTests: XCTestCase {
    func testBuildsDXMTEnvironmentWithMergedOverrides() {
        let paths = AppPaths(
            baseDirectory: URL(fileURLWithPath: "/tmp/drunkafonwine-test"),
            cachesDirectory: URL(fileURLWithPath: "/tmp/drunkafonwine-cache-test")
        )
        let builder = WineEnvironmentBuilder(paths: paths)
        let env = builder.buildEnvironment(
            baseEnvironment: [:],
            prefixURL: paths.prefixURL(named: "skyrim"),
            backend: .dxmt,
            dllOverrides: ["xaudio2_7": "n,b"],
            extraEnvironment: ["DXMT_LOG_LEVEL": "info"],
            enableHUD: true
        )

        XCTAssertEqual(env["WINEARCH"], "win64")
        XCTAssertEqual(env["DXMT_SHADER_CACHE"], "1")
        XCTAssertEqual(env["DXMT_LOG_LEVEL"], "info")
        XCTAssertEqual(env["MTL_HUD_ENABLED"], "1")
        XCTAssertEqual(env["WINEDLLOVERRIDES"], "d3d10core=n,b;d3d11=n,b;dxgi=n,b;xaudio2_7=n,b")
    }

    func testAutoResolutionPrefersWineD3DFor32Bit() {
        let paths = AppPaths(baseDirectory: URL(fileURLWithPath: "/tmp/drunkafonwine-test"))
        let builder = WineEnvironmentBuilder(paths: paths)
        let runtime = RuntimeStatus(isReady: true, dxvkInstalled: true, dxmtInstalled: true)

        XCTAssertEqual(
            builder.resolveBackend(requested: .auto, architecture: .x86, runtimeStatus: runtime),
            .wined3d
        )
        XCTAssertEqual(
            builder.resolveBackend(requested: .auto, architecture: .x64, runtimeStatus: runtime),
            .dxmt
        )
    }
}

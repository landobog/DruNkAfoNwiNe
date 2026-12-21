import XCTest
@testable import DruNkAfoNwiNeCore

final class ShortcutGeneratorTests: XCTestCase {
    func testBuildsEscapedSteamLauncherScriptAndPlist() throws {
        let paths = AppPaths(
            baseDirectory: URL(fileURLWithPath: "/tmp/DruNkAfoNwiNe Test"),
            applicationsDirectory: URL(fileURLWithPath: "/tmp/DruNkAfoNwiNe Apps")
        )
        let generator = ShortcutGenerator(paths: paths)
        let game = GameEntry(
            title: "Half-Life 2: Episode 'One'",
            source: .steam,
            prefixName: "steam",
            steamAppID: "380",
            resolvedBackend: .wined3d
        )

        let script = try generator.buildLauncherScript(
            for: game,
            wineBinaryURL: URL(fileURLWithPath: "/tmp/wine bin/wine")
        )
        XCTAssertTrue(script.hasPrefix("#!/bin/bash\n"))
        XCTAssertTrue(script.contains("-no-sandbox"))
        XCTAssertTrue(script.contains("-cef-disable-gpu"))
        XCTAssertTrue(script.contains("-applaunch"))
        XCTAssertTrue(script.contains("'380'"))

        let plist = generator.buildInfoPlist(
            displayName: "A & B <Game>",
            bundleIdentifier: "org.drunkafonwine.shortcut.test",
            executableName: "launch-test"
        )
        XCTAssertTrue(plist.contains("A &amp; B &lt;Game&gt;"))
        XCTAssertTrue(plist.contains("<string>APPL</string>"))
    }
}

import XCTest
@testable import DruNkAfoNwiNeCore

final class VDFParserTests: XCTestCase {
    func testParsesSteamACFManifest() throws {
        let acf = """
        "AppState"
        {
            "appid"         "220"
            "Universe"      "1"
            "name"          "Half-Life 2"
            "StateFlags"    "4"
            "installdir"    "Half-Life 2"
            "LastUpdated"   "1700000000"
            "SizeOnDisk"    "4812345678"
        }
        """

        let game = try XCTUnwrap(VDFParser().parseSteamGame(fromACF: acf))
        XCTAssertEqual(game.appID, "220")
        XCTAssertEqual(game.name, "Half-Life 2")
        XCTAssertEqual(game.installDir, "Half-Life 2")
        XCTAssertEqual(game.sizeOnDiskBytes, 4_812_345_678)
        XCTAssertTrue(game.isFullyInstalled)
    }

    func testParsesEscapedQuotesAndComments() throws {
        let vdf = """
        // Valve config comment
        "Root"
        {
            "Greeting" "Hello \\"World\\""
            "Nested"
            {
                "Key" "Value"
            }
        }
        """

        let parsed = try VDFParser().parse(vdf)
        XCTAssertEqual(parsed["Root"]?["Greeting"]?.stringValue, "Hello \"World\"")
        XCTAssertEqual(parsed["Root"]?["Nested"]?["Key"]?.stringValue, "Value")
    }

    func testRejectsUnterminatedObject() {
        let invalid = "\"AppState\" { \"appid\" \"440\""
        XCTAssertThrowsError(try VDFParser().parse(invalid)) { error in
            XCTAssertEqual(error as? VDFParserError, .unterminatedObject)
        }
    }
}

import XCTest
@testable import DruNkAfoNwiNeCore

final class ExecutableInspectorTests: XCTestCase {
    func testParsesSyntheticPE32Header() {
        let data = makeSyntheticPE(machine: 0x014C, magic: 0x010B, subsystem: 2)
        let result = ExecutableInspector().parsePEHeader(from: data)

        XCTAssertTrue(result.isValidPE)
        XCTAssertEqual(result.architecture, .x86)
        XCTAssertEqual(result.subsystem, .windowsGUI)
    }

    func testParsesSyntheticPE32PlusHeader() {
        let data = makeSyntheticPE(machine: 0x8664, magic: 0x020B, subsystem: 3)
        let result = ExecutableInspector().parsePEHeader(from: data)

        XCTAssertTrue(result.isValidPE)
        XCTAssertEqual(result.architecture, .x64)
        XCTAssertEqual(result.subsystem, .windowsCUI)
    }

    func testRejectsNonPEBuffer() {
        let data = Data("not-an-exe".utf8)
        let result = ExecutableInspector().parsePEHeader(from: data)
        XCTAssertFalse(result.isValidPE)
        XCTAssertEqual(result.architecture, .unknown)
    }

    func testDerivesCleanDisplayTitle() {
        XCTAssertEqual(
            ExecutableInspector.deriveDisplayTitle(from: "my_retro-game_setup_win32.exe"),
            "My Retro Game"
        )
    }

    private func makeSyntheticPE(machine: UInt16, magic: UInt16, subsystem: UInt16) -> Data {
        var bytes = [UInt8](repeating: 0, count: 256)
        // DOS MZ signature
        bytes[0] = 0x4D
        bytes[1] = 0x5A
        // e_lfanew = 0x40
        bytes[0x3C] = 0x40

        // PE\0\0 signature at 0x40
        bytes[0x40] = 0x50
        bytes[0x41] = 0x45
        // Machine (LE) at 0x44
        bytes[0x44] = UInt8(machine & 0xFF)
        bytes[0x45] = UInt8((machine >> 8) & 0xFF)
        // SizeOfOptionalHeader = 0x60 at 0x54
        bytes[0x54] = 0x60
        // Optional header magic at 0x58
        bytes[0x58] = UInt8(magic & 0xFF)
        bytes[0x59] = UInt8((magic >> 8) & 0xFF)
        // Subsystem at optionalHeader + 68 (0x58 + 0x44 = 0x9C)
        bytes[0x9C] = UInt8(subsystem & 0xFF)
        bytes[0x9D] = UInt8((subsystem >> 8) & 0xFF)

        return Data(bytes)
    }
}

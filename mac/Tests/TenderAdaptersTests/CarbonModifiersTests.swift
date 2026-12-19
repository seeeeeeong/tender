import Carbon.HIToolbox
import XCTest
@testable import TenderAdapters

final class CarbonModifiersTests: XCTestCase {
    func testWindowShortcutModifiers() {
        XCTAssertEqual(
            CarbonModifiers.mask(for: [.control, .option, .command]),
            UInt32(controlKey | optionKey | cmdKey)
        )
    }

    func testShift() {
        XCTAssertEqual(CarbonModifiers.mask(for: [.shift]), UInt32(shiftKey))
        XCTAssertEqual(CarbonModifiers.mask(for: []), 0)
    }
}

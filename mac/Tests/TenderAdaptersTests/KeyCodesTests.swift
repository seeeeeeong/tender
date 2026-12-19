import CoreGraphics
import TenderDomain
import XCTest
@testable import TenderAdapters

final class KeyCodesTests: XCTestCase {
    func testVirtualKeysMatchMacKeyboard() {
        XCTAssertEqual(KeyCodes.virtualKey(for: .backspace), 51)
        XCTAssertEqual(KeyCodes.virtualKey(for: .enter), 36)
        XCTAssertEqual(KeyCodes.virtualKey(for: .tab), 48)
        XCTAssertEqual(KeyCodes.virtualKey(for: .escape), 53)
        XCTAssertEqual(KeyCodes.virtualKey(for: .left), 123)
        XCTAssertEqual(KeyCodes.virtualKey(for: .right), 124)
        XCTAssertEqual(KeyCodes.virtualKey(for: .down), 125)
        XCTAssertEqual(KeyCodes.virtualKey(for: .up), 126)
        XCTAssertEqual(KeyCodes.virtualKey(for: .forwardDelete), 117)
    }

    func testEveryKeyHasDistinctCode() {
        XCTAssertEqual(Set(Key.allCases.map(KeyCodes.virtualKey)).count, Key.allCases.count)
    }

    func testModifierFlags() {
        XCTAssertEqual(KeyCodes.eventFlags(for: [.shift, .command]), [.maskShift, .maskCommand])
        XCTAssertEqual(KeyCodes.eventFlags(for: [.control, .option]), [.maskControl, .maskAlternate])
        XCTAssertEqual(KeyCodes.eventFlags(for: []), [])
    }

    func testArrowAndForwardDeleteCarryFunctionFlags() {
        XCTAssertEqual(KeyCodes.eventFlags(for: .left, modifiers: [.shift]), [.maskShift, .maskNumericPad, .maskSecondaryFn])
        XCTAssertEqual(KeyCodes.eventFlags(for: .forwardDelete, modifiers: []), [.maskSecondaryFn])
        XCTAssertEqual(KeyCodes.eventFlags(for: .enter, modifiers: [.command]), [.maskCommand])
    }
}

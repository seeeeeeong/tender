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
        XCTAssertEqual(KeyCodes.virtualKey(for: .leftBracket), 33)
        XCTAssertEqual(KeyCodes.virtualKey(for: .rightBracket), 30)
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

    func testNavigationChordsAreCommandBrackets() {
        let back = NavigationDirection.back.chord
        let forward = NavigationDirection.forward.chord

        XCTAssertEqual(KeyCodes.virtualKey(for: back.key), 33)
        XCTAssertEqual(KeyCodes.eventFlags(for: back.key, modifiers: back.modifiers), [.maskCommand])
        XCTAssertEqual(KeyCodes.virtualKey(for: forward.key), 30)
        XCTAssertEqual(KeyCodes.eventFlags(for: forward.key, modifiers: forward.modifiers), [.maskCommand])
    }
}

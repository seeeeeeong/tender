import TenderDomain
import XCTest

final class NavigationDirectionTests: XCTestCase {
    func testBackIsCommandLeftBracket() {
        XCTAssertEqual(NavigationDirection.back.chord, KeyChord(key: .leftBracket, modifiers: .command))
    }

    func testForwardIsCommandRightBracket() {
        XCTAssertEqual(NavigationDirection.forward.chord, KeyChord(key: .rightBracket, modifiers: .command))
    }
}

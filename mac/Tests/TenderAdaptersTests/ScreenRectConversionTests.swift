import CoreGraphics
import TenderDomain
import XCTest
@testable import TenderAdapters

final class ScreenRectConversionTests: XCTestCase {
    func testFlipsCocoaRectIntoTopLeftCoordinates() {
        let menuBarless = CGRect(x: 0, y: 0, width: 1512, height: 949)

        XCTAssertEqual(
            ScreenRect(cocoa: menuBarless, primaryDisplayHeight: 982),
            ScreenRect(x: 0, y: 33, width: 1512, height: 949)
        )
    }

    func testDisplayRightOfMainWithDifferentHeight() {
        let viewer = CGRect(x: 1512, y: 58, width: 1224, height: 924)

        XCTAssertEqual(
            ScreenRect(cocoa: viewer, primaryDisplayHeight: 982),
            ScreenRect(x: 1512, y: 0, width: 1224, height: 924)
        )
    }
}

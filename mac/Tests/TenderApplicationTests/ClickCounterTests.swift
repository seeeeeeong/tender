import TenderDomain
import XCTest
@testable import TenderApplication

final class ClickCounterTests: XCTestCase {
    private let point = ScreenPoint(x: 100, y: 100)

    func testFirstPressIsSingleClick() {
        var counter = ClickCounter()

        XCTAssertEqual(counter.press(at: point, time: 10), 1)
    }

    func testQuickNearbyPressesCountUp() {
        var counter = ClickCounter()

        _ = counter.press(at: point, time: 10)
        XCTAssertEqual(counter.press(at: ScreenPoint(x: 102, y: 101), time: 10.3), 2)
        XCTAssertEqual(counter.press(at: point, time: 10.6), 3)
    }

    func testSlowPressStartsOver() {
        var counter = ClickCounter()

        _ = counter.press(at: point, time: 10)

        XCTAssertEqual(counter.press(at: point, time: 10.5), 1)
    }

    func testDistantPressStartsOver() {
        var counter = ClickCounter()

        _ = counter.press(at: point, time: 10)

        XCTAssertEqual(counter.press(at: ScreenPoint(x: 110, y: 100), time: 10.1), 1)
    }
}

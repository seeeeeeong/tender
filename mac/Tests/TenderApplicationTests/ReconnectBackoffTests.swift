import XCTest
@testable import TenderApplication

final class ReconnectBackoffTests: XCTestCase {
    func testStandardDelaysGrowThenCap() {
        let delays = (1...6).map(ReconnectBackoff.standard.delay(afterFailures:))

        XCTAssertEqual(delays, [1, 2, 5, 5, 5, 5])
    }

    func testFirstDelayIsUsedBeforeAnyFailure() {
        XCTAssertEqual(ReconnectBackoff(delays: [3, 4]).delay(afterFailures: 0), 3)
    }
}

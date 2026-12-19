import TenderDomain
import XCTest

final class StreamMappingTests: XCTestCase {
    private let mapping = StreamMapping(
        displayFrame: ScreenRect(x: 1512, y: -40, width: 1224, height: 924),
        streamWidthPixels: 2448
    )

    func testMapsNormalizedPointIntoDisplayFrame() {
        XCTAssertEqual(mapping.point(for: NormalizedPoint(x: 0, y: 0)), ScreenPoint(x: 1512, y: -40))
        XCTAssertEqual(mapping.point(for: NormalizedPoint(x: 0.5, y: 0.25)), ScreenPoint(x: 2124, y: 191))
    }

    func testKeepsFarEdgeInsideDisplay() {
        XCTAssertEqual(mapping.point(for: NormalizedPoint(x: 1, y: 1)), ScreenPoint(x: 2735, y: 883))
    }

    func testConvertsStreamPixelsToPoints() {
        XCTAssertEqual(mapping.points(fromStreamPixels: 40), 20)
        XCTAssertEqual(mapping.points(fromStreamPixels: -10), -5)
    }
}

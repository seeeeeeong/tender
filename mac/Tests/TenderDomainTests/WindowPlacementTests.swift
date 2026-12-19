import TenderDomain
import XCTest

final class WindowPlacementTests: XCTestCase {
    private let source = ScreenRect(x: 0, y: 0, width: 1000, height: 800)
    private let target = ScreenRect(x: 2000, y: 100, width: 600, height: 500)

    func testCenteredWindowStaysCentered() {
        let window = ScreenRect(x: 400, y: 300, width: 200, height: 200)

        XCTAssertEqual(
            WindowPlacement.frame(window, movedFrom: source, into: target),
            ScreenRect(x: 2200, y: 250, width: 200, height: 200)
        )
    }

    func testWindowAtEdgeStaysAtEdge() {
        let window = ScreenRect(x: 800, y: 0, width: 200, height: 200)

        XCTAssertEqual(
            WindowPlacement.frame(window, movedFrom: source, into: target),
            ScreenRect(x: 2400, y: 100, width: 200, height: 200)
        )
    }

    func testOversizedWindowIsClampedToTarget() {
        let window = ScreenRect(x: 0, y: 0, width: 1000, height: 800)

        XCTAssertEqual(WindowPlacement.frame(window, movedFrom: source, into: target), target)
    }

    func testWindowPartlyOutsideSourceIsPulledIn() {
        let window = ScreenRect(x: -100, y: 700, width: 200, height: 200)

        XCTAssertEqual(
            WindowPlacement.frame(window, movedFrom: source, into: target),
            ScreenRect(x: 2000, y: 400, width: 200, height: 200)
        )
    }

    func testFindsDisplayContainingWindowCenter() {
        let main = DisplayArea(id: DisplayID(1), frame: source, visibleFrame: source, isMain: true)
        let other = DisplayArea(id: DisplayID(2), frame: target, visibleFrame: target, isMain: false)
        let displays = [other, main]

        XCTAssertEqual(displays.area(containing: ScreenRect(x: 1900, y: 100, width: 400, height: 100))?.id, DisplayID(2))
        XCTAssertNil(displays.area(containing: ScreenRect(x: 5000, y: 0, width: 10, height: 10)))
        XCTAssertEqual(displays.main?.id, DisplayID(1))
    }
}

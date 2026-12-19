import TenderDomain
import XCTest

final class TrackpadTuningTests: XCTestCase {
    private let tuning = TrackpadTuning.standard

    func testSlowTravelUsesSlowGain() {
        XCTAssertEqual(tuning.gain(atSpeed: 0), 0.8)
        XCTAssertEqual(tuning.gain(atSpeed: 40), 0.8)
        XCTAssertEqual(tuning.cursorTravel(deltaX: 8, deltaY: 0, over: 0.05), ScreenOffset(dx: 1.6, dy: 0))
    }

    func testFastTravelUsesFastGain() {
        XCTAssertEqual(tuning.gain(atSpeed: 1_600), 4.5)
        XCTAssertEqual(tuning.gain(atSpeed: 10_000), 4.5)
        XCTAssertEqual(tuning.cursorTravel(deltaX: 80, deltaY: 0, over: 0.008), ScreenOffset(dx: 90, dy: 0))
    }

    func testGainRisesGentlyThenFaster() {
        let speeds = stride(from: 0.0, through: 2_000, by: 100).map { tuning.gain(atSpeed: $0) }

        XCTAssertEqual(speeds, speeds.sorted())
        XCTAssertEqual(tuning.gain(atSpeed: 820), 0.8 + 3.7 * pow(0.5, 1.3), accuracy: 1e-9)
        XCTAssertLessThan(tuning.gain(atSpeed: 820) - 0.8, (4.5 - 0.8) / 2)
    }

    func testIntervalIsClampedSoBurstsAndPausesStayStable() {
        XCTAssertEqual(
            tuning.cursorTravel(deltaX: 80, deltaY: 0, over: 0),
            tuning.cursorTravel(deltaX: 80, deltaY: 0, over: tuning.shortestInterval)
        )
        XCTAssertEqual(
            tuning.cursorTravel(deltaX: 8, deltaY: 0, over: 30),
            tuning.cursorTravel(deltaX: 8, deltaY: 0, over: tuning.longestInterval)
        )
    }

    func testTravelKeepsDirection() {
        let travel = tuning.cursorTravel(deltaX: -30, deltaY: 40, over: 0.016)

        XCTAssertLessThan(travel.dx, 0)
        XCTAssertEqual(travel.dy / travel.dx, -4.0 / 3.0, accuracy: 1e-9)
    }

    func testScrollConvertsQuarterDensityPixelsToPoints() {
        XCTAssertEqual(tuning.scrollPoints(fromUnits: -80), -40)
        XCTAssertEqual(tuning.scrollPoints(fromUnits: 6), 3)
    }

    func testFlatCurveWhenSpeedsCoincide() {
        let flat = TrackpadTuning(
            slowGain: 2,
            fastGain: 5,
            slowSpeed: 100,
            fastSpeed: 100,
            curveExponent: 1,
            shortestInterval: 0.01,
            longestInterval: 0.1,
            scrollPointsPerDensityPixel: 1
        )

        XCTAssertEqual(flat.gain(atSpeed: 5_000), 2)
    }
}

final class CursorSpaceTests: XCTestCase {
    private let space = CursorSpace(frames: [
        ScreenRect(x: 0, y: 0, width: 1512, height: 982),
        ScreenRect(x: 1512, y: 0, width: 1224, height: 924),
    ])

    func testPointInsideAnyDisplayIsKept() {
        XCTAssertEqual(space.clamp(ScreenPoint(x: 2000, y: 500)), ScreenPoint(x: 2000, y: 500))
        XCTAssertEqual(space.clamp(ScreenPoint(x: 100, y: 950)), ScreenPoint(x: 100, y: 950))
    }

    func testPointOutsideMovesToNearestDisplayEdge() {
        XCTAssertEqual(space.clamp(ScreenPoint(x: -50, y: 100)), ScreenPoint(x: 0, y: 100))
        XCTAssertEqual(space.clamp(ScreenPoint(x: 2000, y: 950)), ScreenPoint(x: 2000, y: 923))
        XCTAssertEqual(space.clamp(ScreenPoint(x: 3000, y: -20)), ScreenPoint(x: 2735, y: 0))
    }

    func testWithoutDisplaysThePointIsKept() {
        XCTAssertEqual(CursorSpace(frames: []).clamp(ScreenPoint(x: -5, y: -5)), ScreenPoint(x: -5, y: -5))
    }
}

import Foundation
import TenderDomain
import XCTest
@testable import TenderApplication

final class TrackpadDispatcherTests: XCTestCase {
    private let start = ScreenPoint(x: 700, y: 500)

    func testSlowMoveTravelsFromCurrentCursor() {
        let injector = RecordingInjector()
        let dispatcher = makeDispatcher(injector: injector)

        dispatcher.dispatch(.move(deltaX: 0, deltaY: -8))

        XCTAssertEqual(injector.injected, [.move(to: ScreenPoint(x: 700, y: 498.4), dragging: false)])
    }

    func testFasterSwipeMovesFurtherForTheSameFingerTravel() {
        let slowInjector = RecordingInjector()
        let slowClock = ManualClock(now: 0)
        let slow = makeDispatcher(injector: slowInjector, clock: slowClock)
        let fastInjector = RecordingInjector()
        let fastClock = ManualClock(now: 0)
        let fast = makeDispatcher(injector: fastInjector, clock: fastClock)

        for _ in 0..<4 {
            slowClock.advance(by: 0.05)
            slow.dispatch(.move(deltaX: 8, deltaY: 0))
            fastClock.advance(by: 0.008)
            fast.dispatch(.move(deltaX: 8, deltaY: 0))
        }

        XCTAssertEqual(destinations(in: slowInjector).last?.x ?? 0, 706.4, accuracy: 1e-9)
        XCTAssertGreaterThan(destinations(in: fastInjector).last?.x ?? 0, 707.5)
    }

    func testConsecutiveMovesContinueFromPlacedPointWhileCursorLags() {
        let injector = RecordingInjector()
        let clock = ManualClock(now: 0)
        let cursor = FakeCursor(at: start)
        let dispatcher = makeDispatcher(injector: injector, cursor: cursor, clock: clock)

        dispatcher.dispatch(.move(deltaX: 8, deltaY: 0))
        clock.advance(by: 0.05)
        dispatcher.dispatch(.move(deltaX: 8, deltaY: 0))

        XCTAssertEqual(destinations(in: injector).map(\.x), [701.6, 703.2])
        XCTAssertEqual(cursor.reads, 1)
    }

    func testRereadsCursorAfterPause() {
        let injector = RecordingInjector()
        let clock = ManualClock(now: 0)
        let cursor = FakeCursor(at: start)
        let dispatcher = makeDispatcher(injector: injector, cursor: cursor, clock: clock)

        dispatcher.dispatch(.move(deltaX: 8, deltaY: 0))
        cursor.current = ScreenPoint(x: 100, y: 100)
        clock.advance(by: TrackpadDispatcher.placementLifetime + 0.1)
        dispatcher.dispatch(.move(deltaX: 8, deltaY: 0))

        XCTAssertEqual(destinations(in: injector).last, ScreenPoint(x: 101.6, y: 100))
    }

    func testCursorCrossesDisplaysAndStopsAtTheirUnion() {
        let injector = RecordingInjector()
        let dispatcher = makeDispatcher(injector: injector, cursor: FakeCursor(at: ScreenPoint(x: 1500, y: 950)))

        dispatcher.dispatch(.move(deltaX: 400, deltaY: 0))
        dispatcher.dispatch(.move(deltaX: 0, deltaY: 400))
        dispatcher.dispatch(.move(deltaX: -32_000, deltaY: -32_000))

        let points = destinations(in: injector)
        XCTAssertEqual(points[0].x, 1500 + 100 * TrackpadTuning.standard.gain(atSpeed: 2_000), accuracy: 1e-9)
        XCTAssertEqual(points[0].y, 923)
        XCTAssertEqual(points[1].y, 923)
        XCTAssertEqual(points[2], ScreenPoint(x: 0, y: 0))
    }

    func testHeldPrimaryButtonTurnsMovesIntoDrags() {
        let injector = RecordingInjector()
        let clock = ManualClock(now: 0)
        let dispatcher = makeDispatcher(injector: injector, clock: clock)
        let steps: [TrackpadInput] = [.button(.primaryDown), .move(deltaX: 8, deltaY: 0), .button(.primaryUp), .move(deltaX: 8, deltaY: 0)]

        for step in steps {
            clock.advance(by: 0.05)
            dispatcher.dispatch(step)
        }

        XCTAssertEqual(injector.injected, [
            .primaryDown(at: start, clickCount: 1),
            .move(to: ScreenPoint(x: 701.6, y: 500), dragging: true),
            .primaryUp(at: ScreenPoint(x: 701.6, y: 500), clickCount: 1),
            .move(to: ScreenPoint(x: 703.2, y: 500), dragging: false),
        ])
    }

    func testQuickSecondTapIsDoubleClickAtCursor() {
        let injector = RecordingInjector()
        let clock = ManualClock(now: 0)
        let dispatcher = makeDispatcher(injector: injector, clock: clock)

        for button in [CursorButton.primaryDown, .primaryUp, .primaryDown, .primaryUp] {
            clock.advance(by: 0.1)
            dispatcher.dispatch(.button(button))
        }

        XCTAssertEqual(injector.injected.suffix(2), [
            .primaryDown(at: start, clickCount: 2),
            .primaryUp(at: start, clickCount: 2),
        ])
    }

    func testSecondaryClickAndScrollActAtCursor() {
        let injector = RecordingInjector()
        let dispatcher = makeDispatcher(injector: injector)

        dispatcher.dispatch(.button(.secondaryClick))
        dispatcher.dispatch(.scroll(deltaX: 0, deltaY: -80))

        XCTAssertEqual(injector.injected, [
            .secondaryClick(at: start),
            .scroll(at: start, deltaX: 0, deltaY: -40),
        ])
    }

    func testNothingIsInjectedWithoutCursorPosition() {
        let injector = RecordingInjector()
        let dispatcher = makeDispatcher(injector: injector, cursor: FakeCursor(at: nil))

        dispatcher.dispatch(.move(deltaX: 8, deltaY: 0))
        dispatcher.dispatch(.button(.primaryDown))
        dispatcher.dispatch(.scroll(deltaX: 0, deltaY: 4))

        XCTAssertTrue(injector.injected.isEmpty)
    }

    func testZeroDeltaDoesNotMoveCursor() {
        let injector = RecordingInjector()
        let dispatcher = makeDispatcher(injector: injector)

        dispatcher.dispatch(.move(deltaX: 0, deltaY: 0))

        XCTAssertTrue(injector.injected.isEmpty)
    }

    private func makeDispatcher(
        injector: RecordingInjector,
        cursor: FakeCursor = FakeCursor(at: ScreenPoint(x: 700, y: 500)),
        clock: ClockPort = ManualClock(now: 0)
    ) -> TrackpadDispatcher {
        TrackpadDispatcher(injector: injector, cursor: cursor, clock: clock)
    }

    private func destinations(in injector: RecordingInjector) -> [ScreenPoint] {
        injector.injected.compactMap { input in
            guard case let .move(point, _) = input else {
                return nil
            }
            return point
        }
    }
}

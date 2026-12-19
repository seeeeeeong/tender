import Foundation
import TenderDomain
import XCTest
@testable import TenderApplication

final class InputDispatcherTests: XCTestCase {
    private let mapping = StreamMapping(
        displayFrame: ScreenRect(x: 1512, y: 0, width: 1224, height: 924),
        streamWidthPixels: 2448
    )
    private let center = NormalizedPoint(x: 0.5, y: 0.5)
    private let centerPoint = ScreenPoint(x: 2124, y: 462)

    func testTapBecomesClickAtGlobalPoint() {
        let injector = RecordingInjector()
        let dispatcher = InputDispatcher(injector: injector, clock: SteppingClock())

        dispatcher.dispatch(.pointer(.primaryDown, center), through: mapping)
        dispatcher.dispatch(.pointer(.primaryUp, center), through: mapping)

        XCTAssertEqual(injector.injected, [
            .primaryDown(at: centerPoint, clickCount: 1),
            .primaryUp(at: centerPoint, clickCount: 1),
        ])
    }

    func testSecondQuickTapIsDoubleClick() {
        let injector = RecordingInjector()
        let dispatcher = InputDispatcher(injector: injector, clock: SteppingClock(step: 0.1))

        for action in [PointerAction.primaryDown, .primaryUp, .primaryDown, .primaryUp] {
            dispatcher.dispatch(.pointer(action, center), through: mapping)
        }

        XCTAssertEqual(injector.injected.suffix(2), [
            .primaryDown(at: centerPoint, clickCount: 2),
            .primaryUp(at: centerPoint, clickCount: 2),
        ])
    }

    func testMoveWhilePressedDrags() {
        let injector = RecordingInjector()
        let dispatcher = InputDispatcher(injector: injector, clock: SteppingClock())

        dispatcher.dispatch(.pointer(.move, center), through: mapping)
        dispatcher.dispatch(.pointer(.primaryDown, center), through: mapping)
        dispatcher.dispatch(.pointer(.move, center), through: mapping)
        dispatcher.dispatch(.pointer(.primaryUp, center), through: mapping)
        dispatcher.dispatch(.pointer(.move, center), through: mapping)

        let moves = injector.injected.compactMap { input -> Bool? in
            guard case let .move(_, dragging) = input else {
                return nil
            }
            return dragging
        }
        XCTAssertEqual(moves, [false, true, false])
    }

    func testScrollConvertsStreamPixelsToPoints() {
        let injector = RecordingInjector()
        let dispatcher = InputDispatcher(injector: injector, clock: SteppingClock())

        dispatcher.dispatch(.scroll(center, deltaX: -10, deltaY: 40), through: mapping)

        XCTAssertEqual(injector.injected, [.scroll(at: centerPoint, deltaX: -5, deltaY: 20)])
    }

    func testSecondaryClickTextAndKeysPassThrough() {
        let injector = RecordingInjector()
        let dispatcher = InputDispatcher(injector: injector, clock: SteppingClock())

        dispatcher.dispatch(.pointer(.secondaryClick, center), through: mapping)
        dispatcher.dispatch(.text("한abc"), through: mapping)
        dispatcher.dispatch(.text(""), through: mapping)
        dispatcher.dispatch(.key(.enter, [.shift, .command]), through: mapping)

        XCTAssertEqual(injector.injected, [
            .secondaryClick(at: centerPoint),
            .text("한abc"),
            .key(.enter, [.shift, .command]),
        ])
    }
}

private final class SteppingClock: ClockPort, @unchecked Sendable {
    private let step: TimeInterval
    private var current: TimeInterval = 0

    init(step: TimeInterval = 0) {
        self.step = step
    }

    func now() -> TimeInterval {
        defer { current += step }
        return current
    }
}

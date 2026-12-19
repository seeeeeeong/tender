import Foundation
import TenderDomain

final class TrackpadDispatcher {
    static let placementLifetime: TimeInterval = 0.3

    private struct Placement {
        let point: ScreenPoint
        let time: TimeInterval
    }

    private let injector: InputInjectorPort
    private let cursor: CursorPort
    private let clock: ClockPort
    private let tuning: TrackpadTuning
    private var clicks = ClickCounter()
    private var pressedClickCount: Int?
    private var lastMoveTime: TimeInterval?
    private var placement: Placement?

    init(injector: InputInjectorPort, cursor: CursorPort, clock: ClockPort, tuning: TrackpadTuning = .standard) {
        self.injector = injector
        self.cursor = cursor
        self.clock = clock
        self.tuning = tuning
    }

    func dispatch(_ input: TrackpadInput) {
        let now = clock.now()
        switch input {
        case let .move(deltaX, deltaY):
            move(deltaX: deltaX, deltaY: deltaY, at: now)
        case let .button(button):
            press(button, at: now)
        case let .scroll(deltaX, deltaY):
            guard let point = position(at: now) else {
                return
            }
            injector.inject(.scroll(
                at: point,
                deltaX: tuning.scrollPoints(fromUnits: deltaX),
                deltaY: tuning.scrollPoints(fromUnits: deltaY)
            ))
        }
    }

    private func move(deltaX: Int, deltaY: Int, at now: TimeInterval) {
        let interval = lastMoveTime.map { now - $0 } ?? tuning.longestInterval
        lastMoveTime = now
        guard deltaX != 0 || deltaY != 0, let start = position(at: now) else {
            return
        }
        let travel = tuning.cursorTravel(deltaX: deltaX, deltaY: deltaY, over: interval)
        let target = CursorSpace(frames: cursor.displayFrames()).clamp(start.offset(by: travel))
        placement = Placement(point: target, time: now)
        injector.inject(.move(to: target, dragging: pressedClickCount != nil))
    }

    private func press(_ button: CursorButton, at now: TimeInterval) {
        guard let point = position(at: now) else {
            return
        }
        switch button {
        case .primaryDown:
            let count = clicks.press(at: point, time: now)
            pressedClickCount = count
            injector.inject(.primaryDown(at: point, clickCount: count))
        case .primaryUp:
            injector.inject(.primaryUp(at: point, clickCount: pressedClickCount ?? 1))
            pressedClickCount = nil
        case .secondaryClick:
            injector.inject(.secondaryClick(at: point))
        }
    }

    private func position(at now: TimeInterval) -> ScreenPoint? {
        if let placement, now - placement.time <= Self.placementLifetime {
            self.placement = Placement(point: placement.point, time: now)
            return placement.point
        }
        guard let actual = cursor.location() else {
            return nil
        }
        placement = Placement(point: actual, time: now)
        return actual
    }
}

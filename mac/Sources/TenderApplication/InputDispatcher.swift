import Foundation
import TenderDomain

final class InputDispatcher {
    private let injector: InputInjectorPort
    private let clock: ClockPort
    private var clicks = ClickCounter()
    private var pressedClickCount: Int?

    init(injector: InputInjectorPort, clock: ClockPort) {
        self.injector = injector
        self.clock = clock
    }

    func dispatch(_ input: ViewerInput, through mapping: StreamMapping) {
        switch input {
        case let .pointer(action, position):
            dispatch(action, at: mapping.point(for: position))
        case let .scroll(position, deltaX, deltaY):
            injector.inject(.scroll(
                at: mapping.point(for: position),
                deltaX: mapping.points(fromStreamPixels: deltaX),
                deltaY: mapping.points(fromStreamPixels: deltaY)
            ))
        case let .text(text):
            guard !text.isEmpty else {
                return
            }
            injector.inject(.text(text))
        case let .key(key, modifiers):
            injector.inject(.key(key, modifiers))
        }
    }

    private func dispatch(_ action: PointerAction, at point: ScreenPoint) {
        switch action {
        case .move:
            injector.inject(.move(to: point, dragging: pressedClickCount != nil))
        case .primaryDown:
            let count = clicks.press(at: point, time: clock.now())
            pressedClickCount = count
            injector.inject(.primaryDown(at: point, clickCount: count))
        case .primaryUp:
            injector.inject(.primaryUp(at: point, clickCount: pressedClickCount ?? 1))
            pressedClickCount = nil
        case .secondaryClick:
            injector.inject(.secondaryClick(at: point))
        }
    }
}

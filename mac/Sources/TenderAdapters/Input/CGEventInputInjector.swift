import CoreGraphics
import TenderDomain

public final class CGEventInputInjector: InputInjectorPort {
    private let source = CGEventSource(stateID: .hidSystemState)

    public init() {}

    public func inject(_ input: InjectedInput) {
        switch input {
        case let .move(point, dragging):
            postMouse(dragging ? .leftMouseDragged : .mouseMoved, at: point, button: .left)
        case let .primaryDown(point, clickCount):
            postMouse(.leftMouseDown, at: point, button: .left, clickCount: clickCount)
        case let .primaryUp(point, clickCount):
            postMouse(.leftMouseUp, at: point, button: .left, clickCount: clickCount)
        case let .secondaryClick(point):
            postMouse(.rightMouseDown, at: point, button: .right)
            postMouse(.rightMouseUp, at: point, button: .right)
        case let .scroll(point, deltaX, deltaY):
            postMouse(.mouseMoved, at: point, button: .left)
            postScroll(deltaX: deltaX, deltaY: deltaY)
        case let .text(text):
            postText(text)
        case let .key(key, modifiers):
            postKey(key, modifiers: modifiers)
        }
    }

    private func postMouse(_ type: CGEventType, at point: ScreenPoint, button: CGMouseButton, clickCount: Int = 1) {
        guard let event = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: point.cgPoint, mouseButton: button) else {
            return
        }
        event.setIntegerValueField(.mouseEventClickState, value: Int64(clickCount))
        event.post(tap: .cghidEventTap)
    }

    private func postScroll(deltaX: Double, deltaY: Double) {
        guard let event = CGEvent(
            scrollWheelEvent2Source: source,
            units: .pixel,
            wheelCount: 2,
            wheel1: Int32(deltaY.rounded()),
            wheel2: Int32(deltaX.rounded()),
            wheel3: 0
        ) else {
            return
        }
        event.post(tap: .cghidEventTap)
    }

    private func postText(_ text: String) {
        for chunk in UnicodeChunks.split(text) {
            for keyDown in [true, false] {
                guard let event = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: keyDown) else {
                    continue
                }
                event.flags = []
                event.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
                event.post(tap: .cghidEventTap)
            }
        }
    }

    private func postKey(_ key: Key, modifiers: Modifiers) {
        let flags = KeyCodes.eventFlags(for: key, modifiers: modifiers)
        for keyDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: KeyCodes.virtualKey(for: key), keyDown: keyDown) else {
                continue
            }
            event.flags = flags
            event.post(tap: .cghidEventTap)
        }
    }
}

import TenderDomain
import TenderProtocol

enum ViewerInputTranslator {
    private static let normalizedRange = Double(UInt16.max)

    static func input(from message: TenderMessage) -> ViewerInput? {
        switch message {
        case let .pointer(action, x, y):
            return pointerAction(action).map { .pointer($0, normalized(x, y)) }
        case let .scroll(x, y, deltaX, deltaY):
            return .scroll(normalized(x, y), deltaX: Int(deltaX), deltaY: Int(deltaY))
        case let .textInput(text):
            return .text(text)
        case let .keyInput(key, modifiers):
            return self.key(key).map { .key($0, self.modifiers(modifiers)) }
        default:
            return nil
        }
    }

    static func trackpad(from message: TenderMessage) -> TrackpadInput? {
        switch message {
        case let .pointerDelta(deltaX, deltaY):
            return .move(deltaX: Int(deltaX), deltaY: Int(deltaY))
        case let .cursorButton(action):
            return cursorButton(action).map(TrackpadInput.button)
        case let .cursorScroll(deltaX, deltaY):
            return .scroll(deltaX: Int(deltaX), deltaY: Int(deltaY))
        default:
            return nil
        }
    }

    static func navigation(from message: TenderMessage) -> NavigationDirection? {
        guard case let .navigate(direction) = message else {
            return nil
        }
        switch direction {
        case 1: return .back
        case 2: return .forward
        default: return nil
        }
    }

    private static func normalized(_ x: UInt16, _ y: UInt16) -> NormalizedPoint {
        NormalizedPoint(x: Double(x) / normalizedRange, y: Double(y) / normalizedRange)
    }

    private static func pointerAction(_ raw: UInt8) -> PointerAction? {
        switch raw {
        case 0: .move
        case 1: .primaryDown
        case 2: .primaryUp
        case 3: .secondaryClick
        default: nil
        }
    }

    private static func cursorButton(_ raw: UInt8) -> CursorButton? {
        switch raw {
        case 1: .primaryDown
        case 2: .primaryUp
        case 3: .secondaryClick
        default: nil
        }
    }

    private static func key(_ raw: UInt8) -> Key? {
        switch raw {
        case 1: .backspace
        case 2: .enter
        case 3: .tab
        case 4: .escape
        case 5: .left
        case 6: .right
        case 7: .up
        case 8: .down
        case 9: .forwardDelete
        default: nil
        }
    }

    private static func modifiers(_ raw: UInt8) -> Modifiers {
        let bits: [(UInt8, Modifiers)] = [(1, .shift), (2, .control), (4, .option), (8, .command)]
        return bits.reduce(into: Modifiers()) { result, bit in
            if raw & bit.0 != 0 {
                result.insert(bit.1)
            }
        }
    }
}

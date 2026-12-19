public struct NormalizedPoint: Equatable, Sendable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public enum PointerAction: Equatable, Sendable {
    case move
    case primaryDown
    case primaryUp
    case secondaryClick
}

public enum Key: Equatable, Sendable, CaseIterable {
    case backspace
    case enter
    case tab
    case escape
    case left
    case right
    case up
    case down
    case forwardDelete
}

public struct Modifiers: OptionSet, Equatable, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let shift = Modifiers(rawValue: 1 << 0)
    public static let control = Modifiers(rawValue: 1 << 1)
    public static let option = Modifiers(rawValue: 1 << 2)
    public static let command = Modifiers(rawValue: 1 << 3)
}

public struct KeyChord: Equatable, Sendable {
    public let key: Key
    public let modifiers: Modifiers

    public init(key: Key, modifiers: Modifiers) {
        self.key = key
        self.modifiers = modifiers
    }
}

public enum ViewerInput: Equatable, Sendable {
    case pointer(PointerAction, NormalizedPoint)
    case scroll(NormalizedPoint, deltaX: Int, deltaY: Int)
    case text(String)
    case key(Key, Modifiers)
}

public enum CursorButton: Equatable, Sendable {
    case primaryDown
    case primaryUp
    case secondaryClick
}

public enum TrackpadInput: Equatable, Sendable {
    case move(deltaX: Int, deltaY: Int)
    case button(CursorButton)
    case scroll(deltaX: Int, deltaY: Int)
}

public enum InjectedInput: Equatable, Sendable {
    case move(to: ScreenPoint, dragging: Bool)
    case primaryDown(at: ScreenPoint, clickCount: Int)
    case primaryUp(at: ScreenPoint, clickCount: Int)
    case secondaryClick(at: ScreenPoint)
    case scroll(at: ScreenPoint, deltaX: Double, deltaY: Double)
    case text(String)
    case key(Key, Modifiers)
}

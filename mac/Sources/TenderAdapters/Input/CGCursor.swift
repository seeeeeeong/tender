import CoreGraphics
import TenderDomain

public final class CGCursor: CursorPort {
    public init() {}

    public func location() -> ScreenPoint? {
        CGEvent(source: nil).map { ScreenPoint($0.location) }
    }

    public func displayFrames() -> [ScreenRect] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else {
            return []
        }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &displays, &count) == .success else {
            return []
        }
        return displays.prefix(Int(count)).map { ScreenRect(CGDisplayBounds($0)) }
    }
}

public struct WindowID: Hashable, Sendable {
    public let rawValue: Int

    public init(_ rawValue: Int) {
        self.rawValue = rawValue
    }
}

public struct WindowSnapshot: Equatable, Sendable {
    public let id: WindowID
    public let frame: ScreenRect
    public let isFullScreen: Bool

    public init(id: WindowID, frame: ScreenRect, isFullScreen: Bool) {
        self.id = id
        self.frame = frame
        self.isFullScreen = isFullScreen
    }
}

public struct DisplayArea: Equatable, Sendable {
    public let id: DisplayID
    public let frame: ScreenRect
    public let visibleFrame: ScreenRect
    public let isMain: Bool

    public init(id: DisplayID, frame: ScreenRect, visibleFrame: ScreenRect, isMain: Bool) {
        self.id = id
        self.frame = frame
        self.visibleFrame = visibleFrame
        self.isMain = isMain
    }
}

extension Array where Element == DisplayArea {
    public func area(of display: DisplayID) -> DisplayArea? {
        first { $0.id == display }
    }

    public func area(containing frame: ScreenRect) -> DisplayArea? {
        first { $0.frame.contains(frame.center) }
    }

    public var main: DisplayArea? {
        first(where: \.isMain) ?? first
    }
}

public enum WindowPlacement {
    public static func frame(_ window: ScreenRect, movedFrom source: ScreenRect, into target: ScreenRect) -> ScreenRect {
        let width = min(window.width, target.width)
        let height = min(window.height, target.height)
        return ScreenRect(
            x: target.x + fraction(window.x - source.x, of: source.width - window.width) * (target.width - width),
            y: target.y + fraction(window.y - source.y, of: source.height - window.height) * (target.height - height),
            width: width,
            height: height
        )
    }

    private static func fraction(_ offset: Double, of freeSpace: Double) -> Double {
        guard freeSpace > 0 else {
            return 0
        }
        return min(max(offset / freeSpace, 0), 1)
    }
}

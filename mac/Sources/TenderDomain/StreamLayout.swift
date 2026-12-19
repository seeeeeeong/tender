public struct PixelSize: Equatable, Sendable {
    public let width: Int
    public let height: Int

    public init(width: Int, height: Int) {
        self.width = width
        self.height = height
    }

    public var even: PixelSize {
        PixelSize(width: Self.even(width), height: Self.even(height))
    }

    public func fitted(inside bounds: PixelSize) -> PixelSize {
        guard width > 0, height > 0 else {
            return PixelSize(width: 0, height: 0)
        }
        let scale = min(Double(bounds.width) / Double(width), Double(bounds.height) / Double(height), 1)
        return PixelSize(
            width: min(Int((Double(width) * scale).rounded()), bounds.width),
            height: min(Int((Double(height) * scale).rounded()), bounds.height)
        ).even
    }

    private static func even(_ length: Int) -> Int {
        length - length % 2
    }
}

public struct MainDisplay: Equatable, Sendable {
    public let id: DisplayID
    public let frame: ScreenRect
    public let pixelSize: PixelSize

    public init(id: DisplayID, frame: ScreenRect, pixelSize: PixelSize) {
        self.id = id
        self.frame = frame
        self.pixelSize = pixelSize
    }
}

public enum StreamLayout: Equatable, Sendable {
    case extend(DisplayGeometry, stream: PixelSize)
    case mirror(MainDisplay, stream: PixelSize)

    public static func extending(onto screen: ViewerScreen, textSize: TextSize) -> StreamLayout {
        .extend(GeometryPolicy.geometry(for: screen, textSize: textSize), stream: screen.pixelSize.even)
    }

    public static func mirroring(_ display: MainDisplay, onto screen: ViewerScreen) -> StreamLayout {
        .mirror(display, stream: display.pixelSize.fitted(inside: screen.pixelSize))
    }

    public var stream: PixelSize {
        switch self {
        case let .extend(_, stream), let .mirror(_, stream):
            stream
        }
    }
}

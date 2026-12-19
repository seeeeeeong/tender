public struct StreamMapping: Equatable, Sendable {
    public let displayFrame: ScreenRect
    public let streamWidthPixels: Int

    public init(displayFrame: ScreenRect, streamWidthPixels: Int) {
        self.displayFrame = displayFrame
        self.streamWidthPixels = streamWidthPixels
    }

    public func point(for normalized: NormalizedPoint) -> ScreenPoint {
        ScreenPoint(
            x: displayFrame.x + Self.offset(normalized.x, across: displayFrame.width),
            y: displayFrame.y + Self.offset(normalized.y, across: displayFrame.height)
        )
    }

    public func points(fromStreamPixels pixels: Int) -> Double {
        guard streamWidthPixels > 0 else {
            return 0
        }
        return Double(pixels) * displayFrame.width / Double(streamWidthPixels)
    }

    private static func offset(_ fraction: Double, across length: Double) -> Double {
        min(max(fraction, 0) * length, max(length - 1, 0))
    }
}

public struct ScreenOffset: Equatable, Sendable {
    public let dx: Double
    public let dy: Double

    public init(dx: Double, dy: Double) {
        self.dx = dx
        self.dy = dy
    }
}

extension ScreenPoint {
    public func offset(by offset: ScreenOffset) -> ScreenPoint {
        ScreenPoint(x: x + offset.dx, y: y + offset.dy)
    }
}

public struct CursorSpace: Equatable, Sendable {
    public let frames: [ScreenRect]

    public init(frames: [ScreenRect]) {
        self.frames = frames
    }

    public func clamp(_ point: ScreenPoint) -> ScreenPoint {
        guard !frames.contains(where: { $0.contains(point) }) else {
            return point
        }
        return frames
            .map { Self.nearest(to: point, in: $0) }
            .min { $0.distance(to: point) < $1.distance(to: point) } ?? point
    }

    private static func nearest(to point: ScreenPoint, in frame: ScreenRect) -> ScreenPoint {
        ScreenPoint(
            x: min(max(point.x, frame.x), max(frame.maxX - 1, frame.x)),
            y: min(max(point.y, frame.y), max(frame.maxY - 1, frame.y))
        )
    }
}

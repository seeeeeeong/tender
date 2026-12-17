public struct ViewerScreen: Equatable, Sendable {
    public let widthPixels: Int
    public let heightPixels: Int
    public let densityDpi: Int

    public init(widthPixels: Int, heightPixels: Int, densityDpi: Int) {
        self.widthPixels = widthPixels
        self.heightPixels = heightPixels
        self.densityDpi = densityDpi
    }
}

public enum GeometryPolicy {
    public static let scale = 2

    public static func geometry(for screen: ViewerScreen) -> DisplayGeometry {
        DisplayGeometry(
            widthPoints: screen.widthPixels / scale,
            heightPoints: screen.heightPixels / scale,
            scale: scale
        )
    }
}

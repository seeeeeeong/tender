public struct ViewerScreen: Equatable, Sendable {
    public let widthPixels: Int
    public let heightPixels: Int
    public let densityDpi: Int

    public init(widthPixels: Int, heightPixels: Int, densityDpi: Int) {
        self.widthPixels = widthPixels
        self.heightPixels = heightPixels
        self.densityDpi = densityDpi
    }

    public var pixelSize: PixelSize {
        PixelSize(width: widthPixels, height: heightPixels)
    }
}

public enum GeometryPolicy {
    public static let scale = 2
    public static let smallestShortSidePoints = 525
    public static let smallestLongSidePoints = 800

    public static func geometry(for screen: ViewerScreen, textSize: TextSize) -> DisplayGeometry {
        let pixelsPerPoint = pixelsPerPoint(for: screen, textSize: textSize)
        let isLandscape = screen.widthPixels > screen.heightPixels
        return DisplayGeometry(
            widthPoints: points(
                screen.widthPixels,
                at: pixelsPerPoint,
                atLeast: isLandscape ? smallestLongSidePoints : smallestShortSidePoints
            ),
            heightPoints: points(
                screen.heightPixels,
                at: pixelsPerPoint,
                atLeast: isLandscape ? smallestShortSidePoints : smallestLongSidePoints
            ),
            scale: scale
        )
    }

    private static func pixelsPerPoint(for screen: ViewerScreen, textSize: TextSize) -> Double {
        let shortSide = Double(min(screen.widthPixels, screen.heightPixels))
        let longSide = Double(max(screen.widthPixels, screen.heightPixels))
        return min(
            textSize.pixelsPerPoint,
            shortSide / Double(smallestShortSidePoints),
            longSide / Double(smallestLongSidePoints)
        )
    }

    private static func points(_ pixels: Int, at pixelsPerPoint: Double, atLeast smallest: Int) -> Int {
        guard pixelsPerPoint > 0 else {
            return smallest
        }
        return max(Int(Double(pixels) / pixelsPerPoint), smallest)
    }
}

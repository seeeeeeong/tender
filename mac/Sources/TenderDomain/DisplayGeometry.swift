public struct DisplayGeometry: Equatable, Sendable {
    public let widthPoints: Int
    public let heightPoints: Int
    public let scale: Int

    public init(widthPoints: Int, heightPoints: Int, scale: Int) {
        self.widthPoints = widthPoints
        self.heightPoints = heightPoints
        self.scale = scale
    }

    public var widthPixels: Int { widthPoints * scale }
    public var heightPixels: Int { heightPoints * scale }
    public var pixelSize: PixelSize { PixelSize(width: widthPixels, height: heightPixels) }
}

public struct DisplayID: Hashable, Sendable {
    public let rawValue: UInt32

    public init(_ rawValue: UInt32) {
        self.rawValue = rawValue
    }
}

public enum StreamMode: String, CaseIterable, Sendable {
    case extend
    case mirror
}

public enum TextSize: String, CaseIterable, Sendable {
    case larger
    case standard
    case moreSpace

    public var pixelsPerPoint: Double {
        switch self {
        case .larger: 2.5
        case .standard: 2
        case .moreSpace: 1.5
        }
    }
}

public struct StreamPreferences: Equatable, Sendable {
    public static let standard = StreamPreferences(mode: .extend, textSize: .standard)

    public var mode: StreamMode
    public var textSize: TextSize

    public init(mode: StreamMode, textSize: TextSize) {
        self.mode = mode
        self.textSize = textSize
    }
}

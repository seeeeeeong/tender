public struct H264EncoderSettings: Sendable {
    public let averageBitRate: Int
    public let expectedFrameRate: Int
    public let maxKeyframeIntervalSeconds: Double

    public init(averageBitRate: Int, expectedFrameRate: Int, maxKeyframeIntervalSeconds: Double) {
        self.averageBitRate = averageBitRate
        self.expectedFrameRate = expectedFrameRate
        self.maxKeyframeIntervalSeconds = maxKeyframeIntervalSeconds
    }

    public static let interactive = H264EncoderSettings(
        averageBitRate: 12_000_000,
        expectedFrameRate: 60,
        maxKeyframeIntervalSeconds: 2
    )
}

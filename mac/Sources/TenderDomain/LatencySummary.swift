import Foundation

public struct LatencySummary: Equatable, Sendable {
    public let renderedFrames: Int
    public let droppedFrames: Int
    public let median: TimeInterval
    public let percentile95: TimeInterval
    public let maximum: TimeInterval

    public init(
        renderedFrames: Int,
        droppedFrames: Int,
        median: TimeInterval,
        percentile95: TimeInterval,
        maximum: TimeInterval
    ) {
        self.renderedFrames = renderedFrames
        self.droppedFrames = droppedFrames
        self.median = median
        self.percentile95 = percentile95
        self.maximum = maximum
    }
}

public struct LatencyWindow {
    private var samples: [TimeInterval] = []
    private var droppedFrames = 0

    public init() {}

    public var isEmpty: Bool { samples.isEmpty && droppedFrames == 0 }

    public mutating func record(latency: TimeInterval) {
        samples.append(latency)
    }

    public mutating func recordDropped(_ count: Int) {
        droppedFrames += count
    }

    public mutating func close() -> LatencySummary {
        let sorted = samples.sorted()
        defer { self = LatencyWindow() }
        return LatencySummary(
            renderedFrames: sorted.count,
            droppedFrames: droppedFrames,
            median: Self.percentile(0.5, of: sorted),
            percentile95: Self.percentile(0.95, of: sorted),
            maximum: sorted.last ?? 0
        )
    }

    private static func percentile(_ fraction: Double, of sorted: [TimeInterval]) -> TimeInterval {
        guard !sorted.isEmpty else {
            return 0
        }
        let index = Int((Double(sorted.count - 1) * fraction).rounded())
        return sorted[index]
    }
}

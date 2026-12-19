import Foundation

public struct TrackpadTuning: Equatable, Sendable {
    public static let unitsPerDensityPixel = 4.0

    public static let standard = TrackpadTuning(
        slowGain: 0.8,
        fastGain: 4.5,
        slowSpeed: 40,
        fastSpeed: 1_600,
        curveExponent: 1.3,
        shortestInterval: 0.008,
        longestInterval: 0.05,
        scrollPointsPerDensityPixel: 2
    )

    public let slowGain: Double
    public let fastGain: Double
    public let slowSpeed: Double
    public let fastSpeed: Double
    public let curveExponent: Double
    public let shortestInterval: TimeInterval
    public let longestInterval: TimeInterval
    public let scrollPointsPerDensityPixel: Double

    public init(
        slowGain: Double,
        fastGain: Double,
        slowSpeed: Double,
        fastSpeed: Double,
        curveExponent: Double,
        shortestInterval: TimeInterval,
        longestInterval: TimeInterval,
        scrollPointsPerDensityPixel: Double
    ) {
        self.slowGain = slowGain
        self.fastGain = fastGain
        self.slowSpeed = slowSpeed
        self.fastSpeed = fastSpeed
        self.curveExponent = curveExponent
        self.shortestInterval = shortestInterval
        self.longestInterval = longestInterval
        self.scrollPointsPerDensityPixel = scrollPointsPerDensityPixel
    }

    public func gain(atSpeed densityPixelsPerSecond: Double) -> Double {
        guard fastSpeed > slowSpeed else {
            return slowGain
        }
        let progress = min(max((densityPixelsPerSecond - slowSpeed) / (fastSpeed - slowSpeed), 0), 1)
        return slowGain + (fastGain - slowGain) * pow(progress, curveExponent)
    }

    public func cursorTravel(deltaX: Int, deltaY: Int, over interval: TimeInterval) -> ScreenOffset {
        let x = Double(deltaX) / Self.unitsPerDensityPixel
        let y = Double(deltaY) / Self.unitsPerDensityPixel
        let elapsed = min(max(interval, shortestInterval), longestInterval)
        let gain = gain(atSpeed: (x * x + y * y).squareRoot() / elapsed)
        return ScreenOffset(dx: x * gain, dy: y * gain)
    }

    public func scrollPoints(fromUnits units: Int) -> Double {
        Double(units) / Self.unitsPerDensityPixel * scrollPointsPerDensityPixel
    }
}

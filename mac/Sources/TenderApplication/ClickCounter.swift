import Foundation
import TenderDomain

struct ClickCounter {
    static let maximumInterval: TimeInterval = 0.4
    static let maximumDistance: Double = 4

    private struct Press {
        let point: ScreenPoint
        let time: TimeInterval
        let count: Int
    }

    private var lastPress: Press?

    mutating func press(at point: ScreenPoint, time: TimeInterval) -> Int {
        let count = lastPress.map { continues($0, at: point, time: time) ? $0.count + 1 : 1 } ?? 1
        lastPress = Press(point: point, time: time, count: count)
        return count
    }

    private func continues(_ previous: Press, at point: ScreenPoint, time: TimeInterval) -> Bool {
        time - previous.time <= Self.maximumInterval && previous.point.distance(to: point) <= Self.maximumDistance
    }
}

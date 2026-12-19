import Foundation

public struct ReconnectBackoff: Equatable, Sendable {
    public static let standard = ReconnectBackoff(delays: [1, 2, 5])

    private let delays: [TimeInterval]

    public init(delays: [TimeInterval]) {
        precondition(!delays.isEmpty)
        self.delays = delays
    }

    public func delay(afterFailures failures: Int) -> TimeInterval {
        delays[min(max(failures - 1, 0), delays.count - 1)]
    }
}

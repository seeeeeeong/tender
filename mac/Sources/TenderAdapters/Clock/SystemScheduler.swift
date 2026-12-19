import Foundation
import TenderDomain

public final class SystemScheduler: SchedulerPort {
    public init() {}

    public func now() -> Date {
        Date()
    }

    public func sleep(for interval: TimeInterval) async throws {
        try await Task.sleep(nanoseconds: UInt64(max(0, interval) * 1_000_000_000))
    }
}

import CoreMedia
import TenderDomain

public final class HostClock: ClockPort {
    public init() {}

    public func now() -> TimeInterval {
        CMClockGetTime(CMClockGetHostTimeClock()).seconds
    }
}

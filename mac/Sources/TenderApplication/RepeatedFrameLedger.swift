import Foundation

final class RepeatedFrameLedger: @unchecked Sendable {
    private static let capacity = 64
    private static let matchTolerance: TimeInterval = 0.000_002

    private let lock = NSLock()
    private var presentationTimes: [TimeInterval] = []

    func remember(_ presentationTime: TimeInterval) {
        lock.withLock {
            presentationTimes.append(presentationTime)
            if presentationTimes.count > Self.capacity {
                presentationTimes.removeFirst(presentationTimes.count - Self.capacity)
            }
        }
    }

    func consume(_ presentationTime: TimeInterval) -> Bool {
        lock.withLock {
            guard let index = presentationTimes.firstIndex(where: { abs($0 - presentationTime) < Self.matchTolerance }) else {
                return false
            }
            presentationTimes.remove(at: index)
            return true
        }
    }
}

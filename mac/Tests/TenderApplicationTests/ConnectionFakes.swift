import Foundation
import TenderDomain
@testable import TenderApplication

enum LinkOutcome {
    case refuse(Error)
    case accept
}

struct DescribedError: LocalizedError, Equatable {
    let errorDescription: String?

    init(_ description: String) {
        errorDescription = description
    }
}

final class ControlledViewerLink: ViewerLinkPort, @unchecked Sendable {
    static let unreachable = DescribedError("unreachable")

    private let lock = NSLock()
    private var outcomes: [LinkOutcome]
    private var events: AsyncThrowingStream<ViewerEvent, Error>.Continuation?
    private var connects = 0
    private var closes = 0

    init(outcomes: [LinkOutcome] = []) {
        self.outcomes = outcomes
    }

    var connectCount: Int { lock.withLock { connects } }
    var closeCount: Int { lock.withLock { closes } }
    var isOpen: Bool { lock.withLock { events != nil } }

    func connect() async throws -> AsyncThrowingStream<ViewerEvent, Error> {
        let outcome = lock.withLock {
            connects += 1
            return outcomes.isEmpty ? .refuse(Self.unreachable) : outcomes.removeFirst()
        }
        switch outcome {
        case let .refuse(error):
            throw error
        case .accept:
            let (stream, continuation) = AsyncThrowingStream.makeStream(of: ViewerEvent.self)
            lock.withLock { events = continuation }
            return stream
        }
    }

    func send(_ event: ViewerEvent) {
        _ = lock.withLock { events }?.yield(event)
    }

    func drop(with error: Error? = nil) {
        let continuation = lock.withLock {
            defer { events = nil }
            return events
        }
        continuation?.finish(throwing: error)
    }

    func announceStream(_ geometry: DisplayGeometry) throws {}

    func accept(_ frame: EncodedFrame) throws {}

    func close() throws {
        lock.withLock {
            closes += 1
            events = nil
        }
    }
}

@MainActor
final class FakeSessionFactory: ViewerSessionFactory {
    let link: ControlledViewerLink
    let display = SpyVirtualDisplay()
    let clock = ManualClock(now: 100)
    var failure: Error?
    private(set) var requested: [ViewerEndpoint] = []

    init(link: ControlledViewerLink) {
        self.link = link
    }

    func makeSession(for endpoint: ViewerEndpoint, observer: SessionObserverPort) throws -> ViewerSession {
        requested.append(endpoint)
        if let failure {
            throw failure
        }
        return ViewerSession(
            display: display,
            source: SpyFrameSource(),
            link: link,
            clock: clock,
            observer: observer,
            injector: RecordingInjector(),
            windows: WindowShuttle(
                arranger: FakeWindowArranger(),
                layout: FakeDisplayLayout(areas: [TestDisplays.main, TestDisplays.viewer])
            )
        )
    }
}

final class ManualScheduler: SchedulerPort, @unchecked Sendable {
    private struct Sleeper {
        let wakeAt: Date
        let continuation: CheckedContinuation<Void, Error>
    }

    private let lock = NSLock()
    private var current: Date
    private var sleepers: [UUID: Sleeper] = [:]
    private var delays: [TimeInterval] = []

    init(now: Date) {
        current = now
    }

    var requestedDelays: [TimeInterval] { lock.withLock { delays } }

    func now() -> Date {
        lock.withLock { current }
    }

    func sleep(for interval: TimeInterval) async throws {
        let id = UUID()
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                let cancelled = lock.withLock {
                    delays.append(interval)
                    guard !Task.isCancelled else {
                        return true
                    }
                    sleepers[id] = Sleeper(wakeAt: current.addingTimeInterval(interval), continuation: continuation)
                    return false
                }
                if cancelled {
                    continuation.resume(throwing: CancellationError())
                }
            }
        } onCancel: {
            lock.withLock { sleepers.removeValue(forKey: id) }?.continuation.resume(throwing: CancellationError())
        }
    }

    func advance(by interval: TimeInterval) {
        let due = lock.withLock {
            current = current.addingTimeInterval(interval)
            let now = current
            let due = sleepers.filter { $0.value.wakeAt <= now }
            due.keys.forEach { sleepers.removeValue(forKey: $0) }
            return due.values.map(\.continuation)
        }
        due.forEach { $0.resume() }
    }
}

final class InMemoryEndpointStore: EndpointStorePort {
    private(set) var saved: [[ViewerEndpoint]] = []
    private var endpoints: [ViewerEndpoint]

    init(_ endpoints: [ViewerEndpoint] = []) {
        self.endpoints = endpoints
    }

    func load() -> [ViewerEndpoint] {
        endpoints
    }

    func save(_ endpoints: [ViewerEndpoint]) {
        self.endpoints = endpoints
        saved.append(endpoints)
    }
}

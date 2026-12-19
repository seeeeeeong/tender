import Foundation
import TenderDomain

@MainActor
public final class ConnectionCoordinator {
    public static let closedByPhoneReason = "The phone closed the connection"

    public private(set) var state: ConnectionState = .idle {
        didSet {
            if state != oldValue {
                onChange?()
            }
        }
    }

    public private(set) var recentEndpoints: RecentEndpoints {
        didSet {
            store.save(recentEndpoints.endpoints)
            onChange?()
        }
    }

    public var onChange: (() -> Void)?

    private let sessions: ViewerSessionFactory
    private let scheduler: SchedulerPort
    private let store: EndpointStorePort
    private let backoff: ReconnectBackoff
    private let displayName: String
    private var attempt: Task<Void, Never>?
    private var attemptID = 0

    public init(
        sessions: ViewerSessionFactory,
        scheduler: SchedulerPort,
        store: EndpointStorePort,
        backoff: ReconnectBackoff = .standard,
        displayName: String
    ) {
        self.sessions = sessions
        self.scheduler = scheduler
        self.store = store
        self.backoff = backoff
        self.displayName = displayName
        recentEndpoints = RecentEndpoints(store.load())
    }

    public func connect(to endpoint: ViewerEndpoint) {
        recentEndpoints.remember(endpoint)
        let previous = attempt
        previous?.cancel()
        attemptID += 1
        let id = attemptID
        state = .connecting(endpoint)
        attempt = Task { [weak self] in
            await previous?.value
            await self?.keepConnected(to: endpoint, attempt: id)
        }
    }

    public func disconnect() {
        attempt?.cancel()
        attemptID += 1
        state = .idle
    }

    public func shutDown() async {
        disconnect()
        await attempt?.value
    }

    func streamStarted(_ geometry: DisplayGeometry, attempt id: Int) {
        guard id == attemptID, let endpoint = state.endpoint else {
            return
        }
        state = .streaming(endpoint, stream: geometry, latency: currentLatency)
    }

    func latencyMeasured(_ summary: LatencySummary, attempt id: Int) {
        guard id == attemptID, case let .streaming(endpoint, stream, _) = state else {
            return
        }
        state = .streaming(endpoint, stream: stream, latency: summary)
    }

    private var currentLatency: LatencySummary? {
        guard case let .streaming(_, _, latency) = state else {
            return nil
        }
        return latency
    }

    private var isStreaming: Bool {
        guard case .streaming = state else {
            return false
        }
        return true
    }

    private func isCurrent(_ id: Int) -> Bool {
        id == attemptID && !Task.isCancelled
    }

    private func keepConnected(to endpoint: ViewerEndpoint, attempt id: Int) async {
        var failures = 0
        while isCurrent(id) {
            state = .connecting(endpoint)
            let reason = await runSession(to: endpoint, attempt: id)
            guard isCurrent(id) else {
                return
            }
            failures = isStreaming ? 1 : failures + 1
            let delay = backoff.delay(afterFailures: failures)
            state = .failed(endpoint, reason: reason, retryAt: scheduler.now().addingTimeInterval(delay))
            do {
                try await scheduler.sleep(for: delay)
            } catch {
                return
            }
        }
    }

    private func runSession(to endpoint: ViewerEndpoint, attempt id: Int) async -> String {
        do {
            let relay = SessionRelay(coordinator: self, attempt: id)
            let session = try sessions.makeSession(for: endpoint, observer: relay)
            try await session.run(displayName: displayName)
            return Self.closedByPhoneReason
        } catch {
            return error.localizedDescription
        }
    }
}

@MainActor
private final class SessionRelay: SessionObserverPort {
    private weak var coordinator: ConnectionCoordinator?
    private let attempt: Int

    init(coordinator: ConnectionCoordinator, attempt: Int) {
        self.coordinator = coordinator
        self.attempt = attempt
    }

    func streamStarted(_ geometry: DisplayGeometry) {
        coordinator?.streamStarted(geometry, attempt: attempt)
    }

    func latencyMeasured(_ summary: LatencySummary) {
        coordinator?.latencyMeasured(summary, attempt: attempt)
    }
}

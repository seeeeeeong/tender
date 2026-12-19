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

    public private(set) var target: ConnectionTarget?

    public private(set) var preferences: StreamPreferences {
        didSet {
            guard preferences != oldValue else {
                return
            }
            preferenceStore.save(preferences)
            session?.apply(preferences)
            onChange?()
        }
    }

    public var onChange: (() -> Void)?

    public var isMirroring: Bool {
        guard case .streaming = state else {
            return false
        }
        return preferences.mode == .mirror
    }

    private let connector: PhoneConnector
    private let sessions: ViewerSessionFactory
    private let pairing: PairingService
    private let scheduler: SchedulerPort
    private let store: EndpointStorePort
    private let preferenceStore: StreamPreferencesStorePort
    private let backoff: ReconnectBackoff
    private let displayName: String
    private var attempt: Task<Void, Never>?
    private var attemptID = 0
    private var connectedPhone: ConnectedPhone?
    private var session: ViewerSession?

    public init(
        connector: PhoneConnector,
        sessions: ViewerSessionFactory,
        pairing: PairingService,
        scheduler: SchedulerPort,
        store: EndpointStorePort,
        preferenceStore: StreamPreferencesStorePort,
        backoff: ReconnectBackoff = .standard,
        displayName: String
    ) {
        self.connector = connector
        self.sessions = sessions
        self.pairing = pairing
        self.scheduler = scheduler
        self.store = store
        self.preferenceStore = preferenceStore
        self.backoff = backoff
        self.displayName = displayName
        recentEndpoints = RecentEndpoints(store.load())
        preferences = preferenceStore.load()
    }

    public func setMode(_ mode: StreamMode) {
        preferences.mode = mode
    }

    public func setTextSize(_ textSize: TextSize) {
        preferences.textSize = textSize
    }

    public func connectAutomatically() {
        start(.pairedPhones)
    }

    public func connect(to endpoint: ViewerEndpoint) {
        recentEndpoints.remember(endpoint)
        start(.host(endpoint))
    }

    public func disconnect() {
        attempt?.cancel()
        attemptID += 1
        target = nil
        connectedPhone = nil
        state = .idle
    }

    public func shutDown() async {
        disconnect()
        await attempt?.value
    }

    public func beginPairing() -> PairingInvitation {
        let invitation = pairing.beginPairing()
        if !isStreaming {
            start(target ?? .pairedPhones)
        }
        return invitation
    }

    public func endPairing() {
        let wasPairing = pairing.isPairing
        pairing.endPairing()
        if wasPairing, !isStreaming, let target {
            start(target)
        }
    }

    public func forget(_ phone: DeviceID) {
        pairing.forget(phone)
        if connectedPhone?.id == phone, let target {
            start(target)
        }
    }

    func streamStarted(_ stream: PixelSize, attempt id: Int) {
        guard id == attemptID, let connectedPhone else {
            return
        }
        state = .streaming(connectedPhone, stream: stream, latency: currentLatency)
    }

    func latencyMeasured(_ summary: LatencySummary, attempt id: Int) {
        guard id == attemptID, case let .streaming(phone, stream, _) = state else {
            return
        }
        state = .streaming(phone, stream: stream, latency: summary)
    }

    func phoneNamed(_ name: String, attempt id: Int) {
        guard id == attemptID, let phone = connectedPhone else {
            return
        }
        pairing.rename(phone.id, to: name)
        let renamed = ConnectedPhone(id: phone.id, name: pairing.phone(phone.id)?.name ?? phone.name, route: phone.route)
        connectedPhone = renamed
        if case let .streaming(_, stream, latency) = state {
            state = .streaming(renamed, stream: stream, latency: latency)
        }
    }

    func addressesReported(_ addresses: [ViewerEndpoint], attempt id: Int) {
        guard id == attemptID, let phone = connectedPhone else {
            return
        }
        pairing.update(phone.id, addresses: addresses)
    }

    private func start(_ target: ConnectionTarget) {
        let previous = attempt
        previous?.cancel()
        attemptID += 1
        let id = attemptID
        self.target = target
        connectedPhone = nil
        state = .connecting(target)
        attempt = Task { [weak self] in
            await previous?.value
            await self?.keepConnected(to: target, attempt: id)
        }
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

    private func keepConnected(to target: ConnectionTarget, attempt id: Int) async {
        var failures = 0
        while isCurrent(id) {
            state = .connecting(target)
            let reason = await runSession(to: target, attempt: id)
            guard isCurrent(id) else {
                return
            }
            failures = isStreaming ? 1 : failures + 1
            connectedPhone = nil
            let delay = backoff.delay(afterFailures: failures)
            state = .failed(target, reason: reason, retryAt: scheduler.now().addingTimeInterval(delay))
            do {
                try await scheduler.sleep(for: delay)
            } catch {
                return
            }
        }
    }

    private func runSession(to target: ConnectionTarget, attempt id: Int) async -> String {
        do {
            let connection = try await connector.connect(to: target)
            guard isCurrent(id) else {
                try? connection.link.close()
                return ""
            }
            connectedPhone = ConnectedPhone(id: connection.phone.id, name: connection.phone.name, route: connection.route)
            let relay = SessionRelay(coordinator: self, attempt: id)
            let session = sessions.makeSession(on: connection.link, preferences: preferences, observer: relay)
            self.session = session
            defer {
                if self.session === session {
                    self.session = nil
                }
            }
            try await session.run(connection.events, displayName: displayName)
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

    func streamStarted(_ stream: PixelSize) {
        coordinator?.streamStarted(stream, attempt: attempt)
    }

    func latencyMeasured(_ summary: LatencySummary) {
        coordinator?.latencyMeasured(summary, attempt: attempt)
    }

    func phoneNamed(_ name: String) {
        coordinator?.phoneNamed(name, attempt: attempt)
    }

    func addressesReported(_ addresses: [ViewerEndpoint]) {
        coordinator?.addressesReported(addresses, attempt: attempt)
    }
}

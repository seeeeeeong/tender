import Foundation
import TenderDomain
import XCTest
@testable import TenderApplication

@MainActor
final class ConnectionCoordinatorTests: XCTestCase {
    private let phone = ViewerEndpoint(host: "192.168.0.7")
    private let otherPhone = ViewerEndpoint(host: "172.20.10.1", port: 7421)
    private let start = Date(timeIntervalSince1970: 1_000)
    private let unfolded = ViewerScreen(widthPixels: 2448, heightPixels: 1848, densityDpi: 420)
    private let unfoldedGeometry = DisplayGeometry(widthPoints: 1224, heightPoints: 924, scale: 2)

    private var link = ControlledViewerLink()
    private var factory: FakeSessionFactory!
    private var scheduler: ManualScheduler!
    private var store = InMemoryEndpointStore()
    private var coordinator: ConnectionCoordinator!

    override func setUp() async throws {
        makeCoordinator(outcomes: [])
    }

    func testStartsIdle() {
        XCTAssertEqual(coordinator.state, .idle)
    }

    func testConnectingThenStreamingOnceThePhoneDescribesItsScreen() async throws {
        makeCoordinator(outcomes: [.accept])

        coordinator.connect(to: phone)

        XCTAssertEqual(coordinator.state, .connecting(phone))
        try await waitUntil { self.link.isOpen }
        XCTAssertEqual(coordinator.state, .connecting(phone))
        link.send(.screen(unfolded))
        try await waitUntil { self.coordinator.state == .streaming(self.phone, stream: self.unfoldedGeometry, latency: nil) }
        XCTAssertEqual(factory.requested, [phone])
    }

    func testStreamingStateCarriesLatestLatency() async throws {
        makeCoordinator(outcomes: [.accept])
        coordinator.connect(to: phone)
        try await waitUntil { self.link.isOpen }
        link.send(.screen(unfolded))
        try await waitUntil { self.isStreaming }

        factory.clock.advance(by: ViewerSession.latencyReportInterval)
        link.send(.frameRendered(presentationTime: factory.clock.now() - 0.030))

        try await waitUntil { self.latency != nil }
        XCTAssertEqual(try XCTUnwrap(latency).median, 0.030, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(latency).renderedFrames, 1)
    }

    func testUnreachablePhoneIsRetriedWithCappedBackoff() async throws {
        coordinator.connect(to: phone)

        try await waitUntil { self.scheduler.requestedDelays.count == 1 }
        XCTAssertEqual(coordinator.state, .failed(phone, reason: "unreachable", retryAt: start.addingTimeInterval(1)))

        scheduler.advance(by: 1)
        try await waitUntil { self.scheduler.requestedDelays.count == 2 }
        XCTAssertEqual(coordinator.state, .failed(phone, reason: "unreachable", retryAt: start.addingTimeInterval(3)))

        scheduler.advance(by: 2)
        try await waitUntil { self.scheduler.requestedDelays.count == 3 }
        scheduler.advance(by: 5)
        try await waitUntil { self.scheduler.requestedDelays.count == 4 }

        XCTAssertEqual(scheduler.requestedDelays, [1, 2, 5, 5])
        XCTAssertEqual(link.connectCount, 4)
        XCTAssertEqual(coordinator.state, .failed(phone, reason: "unreachable", retryAt: start.addingTimeInterval(13)))
    }

    func testDoesNotRetryBeforeTheBackoffElapses() async throws {
        coordinator.connect(to: phone)
        try await waitUntil { self.scheduler.requestedDelays.count == 1 }

        scheduler.advance(by: 0.5)
        try await settle()

        XCTAssertEqual(link.connectCount, 1)
    }

    func testDropAfterStreamingTearsDownAndReconnectsAfterOneSecond() async throws {
        makeCoordinator(outcomes: [.refuse(ControlledViewerLink.unreachable), .accept, .accept])
        coordinator.connect(to: phone)
        try await waitUntil { self.scheduler.requestedDelays == [1] }
        scheduler.advance(by: 1)
        try await waitUntil { self.link.isOpen }
        link.send(.screen(unfolded))
        try await waitUntil { self.isStreaming }

        link.drop(with: DescribedError("connection reset"))

        try await waitUntil { self.scheduler.requestedDelays == [1, 1] }
        XCTAssertEqual(coordinator.state, .failed(phone, reason: "connection reset", retryAt: start.addingTimeInterval(2)))
        XCTAssertTrue(factory.display.destroyed)

        scheduler.advance(by: 1)
        try await waitUntil { self.link.isOpen }
        link.send(.screen(unfolded))
        try await waitUntil { self.isStreaming }
        XCTAssertEqual(link.connectCount, 3)
    }

    func testPhoneClosingTheConnectionIsReportedAndRetried() async throws {
        makeCoordinator(outcomes: [.accept])
        coordinator.connect(to: phone)
        try await waitUntil { self.link.isOpen }

        link.drop()

        try await waitUntil { self.scheduler.requestedDelays == [1] }
        XCTAssertEqual(
            coordinator.state,
            .failed(phone, reason: ConnectionCoordinator.closedByPhoneReason, retryAt: start.addingTimeInterval(1))
        )
    }

    func testSessionThatCannotBeCreatedIsAFailure() async throws {
        factory.failure = DescribedError("bad port")

        coordinator.connect(to: phone)

        try await waitUntil { self.scheduler.requestedDelays == [1] }
        XCTAssertEqual(coordinator.state, .failed(phone, reason: "bad port", retryAt: start.addingTimeInterval(1)))
        XCTAssertEqual(link.connectCount, 0)
    }

    func testDisconnectWhileWaitingStopsRetries() async throws {
        coordinator.connect(to: phone)
        try await waitUntil { self.scheduler.requestedDelays.count == 1 }

        coordinator.disconnect()
        scheduler.advance(by: 60)
        try await settle()

        XCTAssertEqual(coordinator.state, .idle)
        XCTAssertEqual(link.connectCount, 1)
        XCTAssertEqual(scheduler.requestedDelays, [1])
    }

    func testDisconnectWhileStreamingTearsDownWithoutRetrying() async throws {
        makeCoordinator(outcomes: [.accept, .accept])
        coordinator.connect(to: phone)
        try await waitUntil { self.link.isOpen }
        link.send(.screen(unfolded))
        try await waitUntil { self.isStreaming }

        await coordinator.shutDown()

        XCTAssertEqual(coordinator.state, .idle)
        XCTAssertTrue(factory.display.destroyed)
        XCTAssertEqual(link.closeCount, 1)
        scheduler.advance(by: 60)
        try await settle()
        XCTAssertEqual(link.connectCount, 1)
        XCTAssertEqual(scheduler.requestedDelays, [])
    }

    func testConnectingElsewhereReplacesTheCurrentSession() async throws {
        makeCoordinator(outcomes: [.accept])
        coordinator.connect(to: phone)
        try await waitUntil { self.link.isOpen }
        link.send(.screen(unfolded))
        try await waitUntil { self.isStreaming }

        coordinator.connect(to: otherPhone)

        try await waitUntil { self.factory.requested.count == 2 }
        try await waitUntil { self.scheduler.requestedDelays == [1] }
        XCTAssertEqual(factory.requested, [phone, otherPhone])
        XCTAssertEqual(coordinator.state.endpoint, otherPhone)
        XCTAssertTrue(factory.display.destroyed)
    }

    func testLoadsRememberedEndpoints() {
        store = InMemoryEndpointStore([otherPhone, phone])
        makeCoordinator(outcomes: [])

        XCTAssertEqual(coordinator.recentEndpoints.endpoints, [otherPhone, phone])
    }

    func testConnectRemembersEndpointMostRecentFirst() async throws {
        coordinator.connect(to: phone)
        coordinator.connect(to: otherPhone)
        coordinator.connect(to: phone)

        XCTAssertEqual(coordinator.recentEndpoints.endpoints, [phone, otherPhone])
        XCTAssertEqual(store.saved.last, [phone, otherPhone])
        coordinator.disconnect()
    }

    func testNotifiesOnStateChanges() async throws {
        var notifications = 0
        coordinator.onChange = { notifications += 1 }

        coordinator.connect(to: phone)
        coordinator.disconnect()

        XCTAssertEqual(notifications, 3)
    }

    private var isStreaming: Bool {
        if case .streaming = coordinator.state {
            return true
        }
        return false
    }

    private var latency: LatencySummary? {
        guard case let .streaming(_, _, latency) = coordinator.state else {
            return nil
        }
        return latency
    }

    private func makeCoordinator(outcomes: [LinkOutcome]) {
        link = ControlledViewerLink(outcomes: outcomes)
        factory = FakeSessionFactory(link: link)
        scheduler = ManualScheduler(now: start)
        coordinator = ConnectionCoordinator(
            sessions: factory,
            scheduler: scheduler,
            store: store,
            displayName: "Tender"
        )
    }

    private func waitUntil(
        _ condition: @MainActor () -> Bool,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        for _ in 0..<2_000 {
            if condition() {
                return
            }
            try await Task.sleep(nanoseconds: 1_000_000)
        }
        XCTFail("condition not met in time", file: file, line: line)
    }

    private func settle() async throws {
        try await Task.sleep(nanoseconds: 50_000_000)
    }
}

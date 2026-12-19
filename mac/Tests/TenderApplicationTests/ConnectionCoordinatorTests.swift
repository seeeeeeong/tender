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
    private let unfoldedGeometry = PixelSize(width: 2448, height: 1848)
    private let mirroredGeometry = PixelSize(width: 2448, height: 1590)

    private var link = ControlledViewerLink()
    private var factory: FakeSessionFactory!
    private var scheduler: ManualScheduler!
    private var store = InMemoryEndpointStore()
    private var preferenceStore = InMemoryPreferencesStore()
    private var pairingStore = InMemoryPairingStore([TestPhones.fold])
    private var pairing: PairingService!
    private let nearby = FakeNearbyPhones()
    private let gateway = FakeGateway()
    private var coordinator: ConnectionCoordinator!

    private var foldOverWiFi: ConnectedPhone {
        ConnectedPhone(id: TestPhones.fold.id, name: "Fold", route: .address(phone))
    }

    override func setUp() async throws {
        makeCoordinator(outcomes: [])
    }

    func testStartsIdle() {
        XCTAssertEqual(coordinator.state, .idle)
    }

    func testConnectingThenStreamingOnceThePhoneDescribesItsScreen() async throws {
        makeCoordinator(outcomes: [.accept])

        coordinator.connect(to: phone)

        XCTAssertEqual(coordinator.state, .connecting(.host(phone)))
        try await waitUntil { self.link.isOpen }
        XCTAssertEqual(coordinator.state, .connecting(.host(phone)))
        link.send(.screen(unfolded))
        try await waitUntil { self.coordinator.state == .streaming(self.foldOverWiFi, stream: self.unfoldedGeometry, latency: nil) }
        XCTAssertEqual(factory.requestedRoutes, [.address(phone)])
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
        XCTAssertEqual(coordinator.state, .failed(.host(phone), reason: "unreachable", retryAt: start.addingTimeInterval(1)))

        scheduler.advance(by: 1)
        try await waitUntil { self.scheduler.requestedDelays.count == 2 }
        XCTAssertEqual(coordinator.state, .failed(.host(phone), reason: "unreachable", retryAt: start.addingTimeInterval(3)))

        scheduler.advance(by: 2)
        try await waitUntil { self.scheduler.requestedDelays.count == 3 }
        scheduler.advance(by: 5)
        try await waitUntil { self.scheduler.requestedDelays.count == 4 }

        XCTAssertEqual(scheduler.requestedDelays, [1, 2, 5, 5])
        XCTAssertEqual(link.connectCount, 4)
        XCTAssertEqual(coordinator.state, .failed(.host(phone), reason: "unreachable", retryAt: start.addingTimeInterval(13)))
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
        XCTAssertEqual(coordinator.state, .failed(.host(phone), reason: "connection reset", retryAt: start.addingTimeInterval(2)))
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
            .failed(.host(phone), reason: ConnectionCoordinator.closedByPhoneReason, retryAt: start.addingTimeInterval(1))
        )
    }

    func testLinkThatCannotBeCreatedIsAFailure() async throws {
        factory.failure = DescribedError("bad port")

        coordinator.connect(to: phone)

        try await waitUntil { self.scheduler.requestedDelays == [1] }
        XCTAssertEqual(coordinator.state, .failed(.host(phone), reason: "bad port", retryAt: start.addingTimeInterval(1)))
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

        try await waitUntil { self.factory.requestedRoutes.count == 2 }
        try await waitUntil { self.scheduler.requestedDelays == [1] }
        XCTAssertEqual(factory.requestedRoutes, [.address(phone), .address(otherPhone)])
        XCTAssertEqual(coordinator.target, .host(otherPhone))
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

    func testAutomaticConnectionUsesDiscoveredRoutesOfPairedPhones() async throws {
        let bonjour = PhoneRoute.service(name: "Fold", domain: "local.")
        nearby.phones = [NearbyPhone(id: TestPhones.fold.id, route: bonjour)]
        gateway.gateway = "192.168.43.1"
        makeCoordinator(outcomes: [])
        let winner = ControlledViewerLink(outcomes: [.accept])
        factory.links[bonjour] = winner

        coordinator.connectAutomatically()

        XCTAssertEqual(coordinator.state, .connecting(.pairedPhones))
        try await waitUntil { winner.isOpen }
        winner.send(.screen(unfolded))
        let expected = ConnectedPhone(id: TestPhones.fold.id, name: "Fold", route: bonjour)
        try await waitUntil { self.coordinator.state == .streaming(expected, stream: self.unfoldedGeometry, latency: nil) }
        XCTAssertEqual(factory.requestedRoutes, [bonjour, .address(ViewerEndpoint(host: "192.168.43.1")), .usb])
        XCTAssertEqual(factory.credentials.first?.knownKeys, [TestPhones.fold.id: TestPhones.fold.key])
        XCTAssertEqual(factory.credentials.first?.pendingKeys, [])
        XCTAssertEqual(pairing.phone(TestPhones.fold.id)?.lastConnected, start)
    }

    func testAutomaticConnectionWithoutPairedPhonesExplainsWhy() async throws {
        pairingStore = InMemoryPairingStore()
        makeCoordinator(outcomes: [])

        coordinator.connectAutomatically()

        try await waitUntil { self.scheduler.requestedDelays == [1] }
        XCTAssertEqual(
            coordinator.state,
            .failed(.pairedPhones, reason: PhoneConnectorError.noPairedPhone.localizedDescription, retryAt: start.addingTimeInterval(1))
        )
        XCTAssertEqual(factory.requestedRoutes, [])
    }

    func testAutomaticConnectionReportsMissingPhoneRatherThanOneRouteError() async throws {
        coordinator.connectAutomatically()

        try await waitUntil { self.scheduler.requestedDelays == [1] }
        XCTAssertEqual(
            coordinator.state,
            .failed(.pairedPhones, reason: PhoneConnectorError.noPhoneFound.localizedDescription, retryAt: start.addingTimeInterval(1))
        )
    }

    func testRejectionByThePhoneIsReported() async throws {
        makeCoordinator(outcomes: [.refuse(LinkError.rejected(.unknownMac))])

        coordinator.connectAutomatically()

        try await waitUntil { self.scheduler.requestedDelays == [1] }
        XCTAssertEqual(
            coordinator.state,
            .failed(.pairedPhones, reason: LinkError.rejected(.unknownMac).localizedDescription, retryAt: start.addingTimeInterval(1))
        )
    }

    func testPhoneNameAndAddressesUpdateThePairingRecord() async throws {
        makeCoordinator(outcomes: [.accept])
        coordinator.connect(to: phone)
        try await waitUntil { self.link.isOpen }
        link.send(.screen(unfolded))
        try await waitUntil { self.isStreaming }
        let addresses = [ViewerEndpoint(host: "192.168.0.10"), ViewerEndpoint(host: "100.64.0.2")]

        link.send(.phoneName("Galaxy Z Fold8"))
        link.send(.addresses(addresses))

        try await waitUntil { self.pairing.phone(TestPhones.fold.id)?.addresses == addresses }
        XCTAssertEqual(pairing.phone(TestPhones.fold.id)?.name, "Galaxy Z Fold8")
        XCTAssertEqual(pairingStore.phones.first?.name, "Galaxy Z Fold8")
        guard case let .streaming(connected, _, _) = coordinator.state else {
            return XCTFail("not streaming")
        }
        XCTAssertEqual(connected.name, "Galaxy Z Fold8")
    }

    func testReportedAddressesBecomeRoutesOnTheNextSearch() async throws {
        pairingStore = InMemoryPairingStore([
            PairedPhone(id: TestPhones.fold.id, key: TestPhones.fold.key, name: "Fold", addresses: [ViewerEndpoint(host: "100.64.0.2")]),
        ])
        makeCoordinator(outcomes: [])

        coordinator.connectAutomatically()

        try await waitUntil { self.scheduler.requestedDelays == [1] }
        XCTAssertEqual(factory.requestedRoutes, [.address(ViewerEndpoint(host: "100.64.0.2")), .usb])
    }

    func testPairingSearchesUnpairedPhonesWithThePendingKeyOnly() async throws {
        let newcomerRoute = PhoneRoute.service(name: "New", domain: "local.")
        nearby.phones = [
            NearbyPhone(id: TestPhones.fold.id, route: .service(name: "Fold", domain: "local.")),
            NearbyPhone(id: TestPhones.newcomer, route: newcomerRoute),
        ]
        makeCoordinator(outcomes: [])

        let invitation = coordinator.beginPairing()

        try await waitUntil { self.scheduler.requestedDelays == [1] }
        XCTAssertEqual(factory.requestedRoutes, [newcomerRoute, .usb])
        XCTAssertEqual(factory.credentials.first?.knownKeys, [:])
        XCTAssertEqual(factory.credentials.first?.pendingKeys, [invitation.key])
        XCTAssertEqual(
            coordinator.state,
            .failed(.pairedPhones, reason: PhoneConnectorError.noPhoneScanned.localizedDescription, retryAt: start.addingTimeInterval(1))
        )
    }

    func testPhoneThatAuthenticatesWithThePendingKeyIsPairedAndStreams() async throws {
        let newcomerRoute = PhoneRoute.service(name: "New", domain: "local.")
        nearby.phones = [NearbyPhone(id: TestPhones.newcomer, route: newcomerRoute)]
        makeCoordinator(outcomes: [])
        let invitation = pairing.beginPairing()
        let newcomer = ControlledViewerLink(outcomes: [.accept], phone: TestPhones.newcomer, key: invitation.key)
        factory.links[newcomerRoute] = newcomer

        coordinator.connectAutomatically()

        try await waitUntil { newcomer.isOpen }
        XCTAssertEqual(pairing.newlyPaired, TestPhones.newcomer)
        XCTAssertNil(pairing.invitation)
        XCTAssertEqual(pairingStore.phones.map(\.id), [TestPhones.fold.id, TestPhones.newcomer])
        newcomer.send(.screen(unfolded))
        let expected = ConnectedPhone(id: TestPhones.newcomer, name: PairedPhone.unnamed, route: newcomerRoute)
        try await waitUntil { self.coordinator.state == .streaming(expected, stream: self.unfoldedGeometry, latency: nil) }
    }

    func testEndingPairingSearchesForPairedPhonesAgain() async throws {
        makeCoordinator(outcomes: [])
        _ = coordinator.beginPairing()
        try await waitUntil { self.scheduler.requestedDelays == [1] }

        coordinator.endPairing()

        try await waitUntil { self.factory.credentials.count == 2 }
        XCTAssertEqual(factory.credentials.last?.knownKeys, [TestPhones.fold.id: TestPhones.fold.key])
        XCTAssertEqual(factory.credentials.last?.pendingKeys, [])
    }

    func testPairingWhileStreamingKeepsTheStream() async throws {
        makeCoordinator(outcomes: [.accept])
        coordinator.connectAutomatically()
        try await waitUntil { self.link.isOpen }
        link.send(.screen(unfolded))
        try await waitUntil { self.isStreaming }

        _ = coordinator.beginPairing()
        try await settle()

        XCTAssertTrue(isStreaming)
        XCTAssertEqual(link.connectCount, 1)
    }

    func testForgettingTheStreamingPhoneDropsIt() async throws {
        makeCoordinator(outcomes: [.accept])
        coordinator.connectAutomatically()
        try await waitUntil { self.link.isOpen }
        link.send(.screen(unfolded))
        try await waitUntil { self.isStreaming }

        coordinator.forget(TestPhones.fold.id)

        try await waitUntil { self.factory.display.destroyed }
        try await waitUntil { self.scheduler.requestedDelays == [1] }
        XCTAssertEqual(pairingStore.phones, [])
        XCTAssertEqual(
            coordinator.state,
            .failed(.pairedPhones, reason: PhoneConnectorError.noPairedPhone.localizedDescription, retryAt: start.addingTimeInterval(1))
        )
    }

    func testLoadsRememberedPreferencesAndStartsSessionsWithThem() async throws {
        let mirror = StreamPreferences(mode: .mirror, textSize: .larger)
        preferenceStore = InMemoryPreferencesStore(mirror)
        makeCoordinator(outcomes: [.accept])

        coordinator.connect(to: phone)

        XCTAssertEqual(coordinator.preferences, mirror)
        try await waitUntil { self.link.isOpen }
        link.send(.screen(unfolded))
        try await waitUntil { self.coordinator.state == .streaming(self.foldOverWiFi, stream: self.mirroredGeometry, latency: nil) }
        XCTAssertEqual(factory.sessionPreferences, [mirror])
        XCTAssertEqual(factory.display.created, [])
    }

    func testChangingPreferencesSavesThemAndNotifies() {
        var notifications = 0
        coordinator.onChange = { notifications += 1 }

        coordinator.setMode(.mirror)
        coordinator.setTextSize(.moreSpace)
        coordinator.setTextSize(.moreSpace)

        XCTAssertEqual(coordinator.preferences, StreamPreferences(mode: .mirror, textSize: .moreSpace))
        XCTAssertEqual(preferenceStore.saved, [
            StreamPreferences(mode: .mirror, textSize: .standard),
            StreamPreferences(mode: .mirror, textSize: .moreSpace),
        ])
        XCTAssertEqual(notifications, 2)
    }

    func testSwitchingToMirrorWhileStreamingRestartsTheStreamOnTheSameConnection() async throws {
        makeCoordinator(outcomes: [.accept])
        coordinator.connect(to: phone)
        try await waitUntil { self.link.isOpen }
        link.send(.screen(unfolded))
        try await waitUntil { self.isStreaming }
        XCTAssertFalse(coordinator.isMirroring)

        coordinator.setMode(.mirror)

        try await waitUntil { self.coordinator.state == .streaming(self.foldOverWiFi, stream: self.mirroredGeometry, latency: nil) }
        XCTAssertTrue(coordinator.isMirroring)
        XCTAssertTrue(factory.display.destroyed)
        XCTAssertEqual(link.announced, [unfoldedGeometry, mirroredGeometry])
        XCTAssertEqual(link.connectCount, 1)
        XCTAssertEqual(link.closeCount, 0)

        coordinator.setMode(.extend)

        try await waitUntil { self.coordinator.state == .streaming(self.foldOverWiFi, stream: self.unfoldedGeometry, latency: nil) }
        XCTAssertFalse(coordinator.isMirroring)
        XCTAssertEqual(factory.display.created.count, 2)
        XCTAssertEqual(link.connectCount, 1)
    }

    func testChangingTextSizeWhileStreamingReconfiguresTheDisplay() async throws {
        makeCoordinator(outcomes: [.accept])
        coordinator.connect(to: phone)
        try await waitUntil { self.link.isOpen }
        link.send(.screen(unfolded))
        try await waitUntil { self.isStreaming }

        coordinator.setTextSize(.moreSpace)

        try await waitUntil { self.factory.display.reconfigured == [DisplayGeometry(widthPoints: 1632, heightPoints: 1232, scale: 2)] }
        try await waitUntil { self.link.announced.count == 2 }
        XCTAssertEqual(link.announced, [unfoldedGeometry, unfoldedGeometry])
        XCTAssertEqual(coordinator.state, .streaming(foldOverWiFi, stream: unfoldedGeometry, latency: nil))
        XCTAssertEqual(link.connectCount, 1)
    }

    func testPreferencesChosenWhileWaitingApplyToTheNextSession() async throws {
        makeCoordinator(outcomes: [.refuse(ControlledViewerLink.unreachable), .accept])
        coordinator.connect(to: phone)
        try await waitUntil { self.scheduler.requestedDelays == [1] }

        coordinator.setMode(.mirror)
        scheduler.advance(by: 1)

        try await waitUntil { self.link.isOpen }
        link.send(.screen(unfolded))
        try await waitUntil { self.coordinator.state == .streaming(self.foldOverWiFi, stream: self.mirroredGeometry, latency: nil) }
        XCTAssertEqual(factory.sessionPreferences, [StreamPreferences(mode: .mirror, textSize: .standard)])
    }

    func testRotationWhileMirroringRefitsTheStream() async throws {
        preferenceStore = InMemoryPreferencesStore(StreamPreferences(mode: .mirror, textSize: .standard))
        makeCoordinator(outcomes: [.accept])
        coordinator.connect(to: phone)
        try await waitUntil { self.link.isOpen }
        link.send(.screen(unfolded))
        try await waitUntil { self.isStreaming }

        link.send(.screen(ViewerScreen(widthPixels: 1848, heightPixels: 2448, densityDpi: 420)))

        let portrait = PixelSize(width: 1848, height: 1200)
        try await waitUntil { self.coordinator.state == .streaming(self.foldOverWiFi, stream: portrait, latency: nil) }
        XCTAssertEqual(link.announced, [mirroredGeometry, portrait])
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
        pairing = makePairing(store: pairingStore)
        coordinator = ConnectionCoordinator(
            connector: PhoneConnector(pairing: pairing, links: factory, nearby: nearby, gateway: gateway, scheduler: scheduler, stagger: 0),
            sessions: factory,
            pairing: pairing,
            scheduler: scheduler,
            store: store,
            preferenceStore: preferenceStore,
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

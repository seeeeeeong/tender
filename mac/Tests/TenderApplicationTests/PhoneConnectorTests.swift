import Foundation
import TenderDomain
import XCTest
@testable import TenderApplication

@MainActor
final class PhoneConnectorTests: XCTestCase {
    private let scheduler = ManualScheduler(now: Date(timeIntervalSince1970: 0))

    func testOpensOnlyTheWinner() async throws {
        let winner = ControlledViewerLink(outcomes: [.accept])
        let factory = FakeSessionFactory(link: winner)
        let connector = makeConnector(factory: factory)

        let connection = try await connector.connect(to: .pairedPhones)

        XCTAssertEqual(connection.phone.id, TestPhones.fold.id)
        XCTAssertEqual(connection.route, .usb)
        XCTAssertEqual(winner.openCount, 1)
    }

    func testPhoneWithAnUnexpectedKeyIsClosedWithoutAProof() async throws {
        let impostor = ControlledViewerLink(outcomes: [.accept], phone: TestPhones.newcomer, key: TestPhones.fold.key)
        let connector = makeConnector(factory: FakeSessionFactory(link: impostor))

        do {
            _ = try await connector.connect(to: .pairedPhones)
            XCTFail("expected a failure")
        } catch {
            XCTAssertEqual(error as? LinkError, .unknownPhone)
        }
        XCTAssertEqual(impostor.openCount, 0)
        XCTAssertEqual(impostor.closeCount, 1)
    }

    func testErrorFromAReachedPhoneWinsOverUnreachableRoutes() async throws {
        let factory = FakeSessionFactory(link: ControlledViewerLink())
        factory.links[.usb] = ControlledViewerLink(outcomes: [.refuse(LinkError.badPhoneProof)])
        let connector = makeConnector(factory: factory, gateway: FakeGateway("172.20.10.1"))

        do {
            _ = try await connector.connect(to: .pairedPhones)
            XCTFail("expected a failure")
        } catch {
            XCTAssertEqual(error as? LinkError, .badPhoneProof)
        }
    }

    func testManualHostReportsItsOwnError() async throws {
        let factory = FakeSessionFactory(link: ControlledViewerLink(outcomes: [.refuse(LinkError.unreachable("refused"))]))
        let connector = makeConnector(factory: factory)

        do {
            _ = try await connector.connect(to: .host(ViewerEndpoint(host: "10.0.0.2")))
            XCTFail("expected a failure")
        } catch {
            XCTAssertEqual(error as? LinkError, .unreachable("refused"))
        }
        XCTAssertEqual(factory.requestedRoutes, [.address(ViewerEndpoint(host: "10.0.0.2"))])
    }

    func testManualHostOffersPendingKeysToo() async throws {
        let pairing = makePairing()
        let invitation = pairing.beginPairing()
        let factory = FakeSessionFactory(link: ControlledViewerLink(outcomes: [.accept], phone: TestPhones.newcomer, key: invitation.key))
        let connector = PhoneConnector(
            pairing: pairing,
            links: factory,
            nearby: FakeNearbyPhones(),
            gateway: FakeGateway(),
            scheduler: scheduler,
            stagger: 0
        )

        let connection = try await connector.connect(to: .host(ViewerEndpoint(host: "10.0.0.2")))

        XCTAssertEqual(connection.phone.id, TestPhones.newcomer)
        XCTAssertEqual(factory.credentials.first?.keys(for: TestPhones.newcomer), [invitation.key])
        XCTAssertEqual(factory.credentials.first?.keys(for: TestPhones.fold.id), [TestPhones.fold.key, invitation.key])
    }

    private func makeConnector(factory: FakeSessionFactory, gateway: FakeGateway = FakeGateway()) -> PhoneConnector {
        PhoneConnector(
            pairing: makePairing(),
            links: factory,
            nearby: FakeNearbyPhones(),
            gateway: gateway,
            scheduler: scheduler,
            stagger: 0
        )
    }
}

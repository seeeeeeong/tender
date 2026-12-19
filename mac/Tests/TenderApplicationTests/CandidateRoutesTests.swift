import Foundation
import TenderDomain
import XCTest
@testable import TenderApplication

final class CandidateRoutesTests: XCTestCase {
    private let foldService = PhoneRoute.service(name: "Fold", domain: "local.")
    private let tabletService = PhoneRoute.service(name: "Tablet", domain: "local.")
    private let strangerService = PhoneRoute.service(name: "Stranger", domain: "local.")

    func testPairedRoutesFollowTheDiscoveryOrder() {
        var fold = TestPhones.fold
        fold.addresses = [ViewerEndpoint(host: "100.64.0.2"), ViewerEndpoint(host: "127.0.0.1")]
        let nearby = [
            NearbyPhone(id: TestPhones.newcomer, route: strangerService),
            NearbyPhone(id: TestPhones.fold.id, route: foldService),
        ]

        let routes = CandidateRoutes.routes(toPaired: [fold], nearby: nearby, gateway: "172.20.10.1")

        XCTAssertEqual(routes, [
            foldService,
            .address(ViewerEndpoint(host: "172.20.10.1")),
            .address(ViewerEndpoint(host: "100.64.0.2")),
            .usb,
        ])
    }

    func testMostRecentlyConnectedPhoneComesFirst() {
        var fold = TestPhones.fold
        fold.lastConnected = Date(timeIntervalSince1970: 10)
        var tablet = TestPhones.tablet
        tablet.lastConnected = Date(timeIntervalSince1970: 20)
        let nearby = [NearbyPhone(id: fold.id, route: foldService), NearbyPhone(id: tablet.id, route: tabletService)]

        let routes = CandidateRoutes.routes(toPaired: [fold, tablet], nearby: nearby, gateway: nil)

        XCTAssertEqual(routes, [tabletService, foldService, .usb])
    }

    func testPairingRoutesSkipAlreadyPairedPhones() {
        let nearby = [
            NearbyPhone(id: TestPhones.fold.id, route: foldService),
            NearbyPhone(id: TestPhones.newcomer, route: strangerService),
        ]

        let routes = CandidateRoutes.routesForPairing(excluding: [TestPhones.fold], nearby: nearby, gateway: "192.168.43.1")

        XCTAssertEqual(routes, [strangerService, .address(ViewerEndpoint(host: "192.168.43.1")), .usb])
    }

    func testGatewayOnLoopbackIsNotRepeated() {
        XCTAssertEqual(CandidateRoutes.routesForPairing(excluding: [], nearby: [], gateway: "127.0.0.1"), [.usb])
    }
}

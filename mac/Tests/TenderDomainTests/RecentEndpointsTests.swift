import TenderDomain
import XCTest

final class RecentEndpointsTests: XCTestCase {
    func testRememberPutsEndpointFirstWithoutDuplicates() {
        var recents = RecentEndpoints([endpoint(1), endpoint(2)])

        recents.remember(endpoint(2))

        XCTAssertEqual(recents.endpoints, [endpoint(2), endpoint(1)])
    }

    func testSamePhoneOnAnotherPortIsADifferentEndpoint() {
        var recents = RecentEndpoints()

        recents.remember(ViewerEndpoint(host: "10.0.0.1"))
        recents.remember(ViewerEndpoint(host: "10.0.0.1", port: 7421))

        XCTAssertEqual(recents.endpoints.count, 2)
    }

    func testKeepsOnlyTheMostRecentFew() {
        var recents = RecentEndpoints()

        (1...7).forEach { recents.remember(endpoint($0)) }

        XCTAssertEqual(recents.endpoints, [endpoint(7), endpoint(6), endpoint(5), endpoint(4), endpoint(3)])
    }

    func testLoadedListIsTrimmedToCapacity() {
        XCTAssertEqual(RecentEndpoints((1...9).map(endpoint)).endpoints.count, RecentEndpoints.capacity)
    }

    func testDefaultPortIsTheProtocolPort() {
        XCTAssertEqual(ViewerEndpoint(host: "phone").port, 7420)
    }

    private func endpoint(_ last: Int) -> ViewerEndpoint {
        ViewerEndpoint(host: "192.168.0.\(last)")
    }
}

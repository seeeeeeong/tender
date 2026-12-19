import Foundation
import TenderDomain
import XCTest
@testable import TenderAdapters

final class UserDefaultsEndpointStoreTests: XCTestCase {
    private var suiteName = ""
    private var defaults: UserDefaults!

    override func setUp() {
        suiteName = "tender.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testEmptyWhenNothingWasSaved() {
        XCTAssertEqual(UserDefaultsEndpointStore(defaults: defaults).load(), [])
    }

    func testRoundTripKeepsOrderAndPorts() {
        let endpoints = [ViewerEndpoint(host: "192.168.0.7"), ViewerEndpoint(host: "127.0.0.1", port: 7421)]

        UserDefaultsEndpointStore(defaults: defaults).save(endpoints)

        XCTAssertEqual(UserDefaultsEndpointStore(defaults: defaults).load(), endpoints)
    }

    func testUnreadableValueLoadsAsEmpty() {
        defaults.set(Data("not json".utf8), forKey: UserDefaultsEndpointStore.defaultKey)

        XCTAssertEqual(UserDefaultsEndpointStore(defaults: defaults).load(), [])
    }
}

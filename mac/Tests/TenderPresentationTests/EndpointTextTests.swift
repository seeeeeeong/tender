import TenderDomain
import XCTest
@testable import TenderPresentation

final class EndpointTextTests: XCTestCase {
    func testPlainHostUsesDefaultPort() {
        XCTAssertEqual(EndpointText.endpoint(from: " 192.168.0.7 "), ViewerEndpoint(host: "192.168.0.7"))
    }

    func testHostWithPort() {
        XCTAssertEqual(EndpointText.endpoint(from: "phone.local:7421"), ViewerEndpoint(host: "phone.local", port: 7421))
    }

    func testBracketedIPv6WithPort() {
        XCTAssertEqual(EndpointText.endpoint(from: "[fe80::1]:7421"), ViewerEndpoint(host: "fe80::1", port: 7421))
    }

    func testBareIPv6IsAHost() {
        XCTAssertEqual(EndpointText.endpoint(from: "fe80::1"), ViewerEndpoint(host: "fe80::1"))
    }

    func testRejectsInvalidInput() {
        ["", "   ", "host:", "host:0", "host:70000", ":7420", "two words", "[fe80::1", "[]"].forEach {
            XCTAssertNil(EndpointText.endpoint(from: $0), $0)
        }
    }

    func testTextHidesDefaultPort() {
        XCTAssertEqual(EndpointText.text(for: ViewerEndpoint(host: "192.168.0.7")), "192.168.0.7")
        XCTAssertEqual(EndpointText.text(for: ViewerEndpoint(host: "192.168.0.7", port: 7421)), "192.168.0.7:7421")
        XCTAssertEqual(EndpointText.text(for: ViewerEndpoint(host: "fe80::1", port: 7421)), "[fe80::1]:7421")
    }

    func testTextParsesBackToTheSameEndpoint() {
        let endpoints = [ViewerEndpoint(host: "a.local"), ViewerEndpoint(host: "fe80::1", port: 9000)]

        XCTAssertEqual(endpoints.map { EndpointText.endpoint(from: EndpointText.text(for: $0)) }, endpoints)
    }
}

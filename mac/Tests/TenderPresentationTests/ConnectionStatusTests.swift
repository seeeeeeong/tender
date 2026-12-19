import Foundation
import TenderApplication
import TenderDomain
import XCTest
@testable import TenderPresentation

final class ConnectionStatusTests: XCTestCase {
    private let phone = ViewerEndpoint(host: "192.168.0.7")
    private let fold = ConnectedPhone(
        id: DeviceID(bytes: Data(repeating: 0xB0, count: 16))!,
        name: "Galaxy Z Fold8",
        route: .usb
    )
    private let now = Date(timeIntervalSince1970: 1_000)
    private let geometry = DisplayGeometry(widthPoints: 1224, heightPoints: 924, scale: 2)

    func testIdle() {
        let status = ConnectionStatus(state: .idle, now: now)

        XCTAssertEqual(status.title, "Not connected")
        XCTAssertEqual(status.details, [])
        XCTAssertEqual(status.symbol, .idle)
        XCTAssertFalse(status.isActive)
    }

    func testLookingForPairedPhones() {
        let status = ConnectionStatus(state: .connecting(.pairedPhones), now: now)

        XCTAssertEqual(status.title, "Looking for your phone")
        XCTAssertEqual(status.symbol, .connecting)
        XCTAssertTrue(status.isActive)
    }

    func testConnectingToAnAddress() {
        let status = ConnectionStatus(state: .connecting(.host(phone)), now: now)

        XCTAssertEqual(status.title, "Connecting to 192.168.0.7")
        XCTAssertTrue(status.isActive)
    }

    func testStreamingBeforeLatencyIsKnown() {
        let status = ConnectionStatus(state: .streaming(fold, stream: geometry, latency: nil), now: now)

        XCTAssertEqual(status.title, "Streaming to Galaxy Z Fold8")
        XCTAssertEqual(status.details, ["Over USB", "2448 x 1848 pixels", "Measuring latency"])
        XCTAssertEqual(status.symbol, .streaming)
    }

    func testStreamingWithLatency() {
        let latency = LatencySummary(renderedFrames: 300, droppedFrames: 0, median: 0.0264, percentile95: 0.0351, maximum: 0.06)

        let status = ConnectionStatus(state: .streaming(fold, stream: geometry, latency: latency), now: now)

        XCTAssertEqual(status.details.last, "Latency 26 ms median, 35 ms p95")
    }

    func testFailedCountsDownToRetry() {
        let state = ConnectionState.failed(.host(phone), reason: "Connection refused", retryAt: now.addingTimeInterval(4.2))

        let status = ConnectionStatus(state: state, now: now)

        XCTAssertEqual(status.title, "Waiting for 192.168.0.7")
        XCTAssertEqual(status.details, ["Connection refused", "Retrying in 5 s"])
        XCTAssertEqual(status.symbol, .failed)
        XCTAssertTrue(status.isActive)
    }

    func testWaitingForPairedPhones() {
        let state = ConnectionState.failed(.pairedPhones, reason: "x", retryAt: now)

        XCTAssertEqual(ConnectionStatus(state: state, now: now).title, "Waiting for your phone")
    }

    func testFailedPastRetryTime() {
        let state = ConnectionState.failed(.host(phone), reason: "x", retryAt: now.addingTimeInterval(-1))

        XCTAssertEqual(ConnectionStatus(state: state, now: now).details.last, "Retrying now")
    }
}

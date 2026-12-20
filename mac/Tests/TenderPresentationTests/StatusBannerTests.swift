import Foundation
import TenderApplication
import TenderDomain
import XCTest
@testable import TenderPresentation

final class StatusBannerTests: XCTestCase {
    private let address = ViewerEndpoint(host: "192.168.0.7")
    private let fold = ConnectedPhone(
        id: DeviceID(bytes: Data(repeating: 0xB0, count: 16))!,
        name: "Galaxy Z Fold8",
        route: .usb
    )
    private let now = Date(timeIntervalSince1970: 1_000)
    private let stream = PixelSize(width: 2448, height: 1848)
    private let latency = LatencySummary(renderedFrames: 300, droppedFrames: 0, median: 0.0341, percentile95: 0.0512, maximum: 0.06)

    func testIdleWithPairedPhonesOffersConnect() {
        let banner = StatusBanner(state: .idle, hasPairedPhones: true, now: now)

        XCTAssertEqual(banner.tone, .idle)
        XCTAssertEqual(banner.title, "Not connected")
        XCTAssertNil(banner.subtitle)
        XCTAssertEqual(banner.action, .connect)
        XCTAssertEqual(banner.action.title, "Connect")
    }

    func testIdleWithoutPhonesOffersPairing() {
        let banner = StatusBanner(state: .idle, hasPairedPhones: false, now: now)

        XCTAssertEqual(banner.subtitle, "No paired phones yet")
        XCTAssertEqual(banner.action, .pair)
        XCTAssertEqual(banner.action.title, "Pair a Phone…")
    }

    func testLookingForPairedPhones() {
        let banner = StatusBanner(state: .connecting(.pairedPhones), hasPairedPhones: true, now: now)

        XCTAssertEqual(banner.tone, .searching)
        XCTAssertEqual(banner.title, "Looking for your phone…")
        XCTAssertEqual(banner.subtitle, "Wi-Fi, hotspot or USB")
        XCTAssertEqual(banner.action, .stop)
    }

    func testConnectingToAnAddress() {
        let banner = StatusBanner(state: .connecting(.host(address)), hasPairedPhones: true, now: now)

        XCTAssertEqual(banner.title, "Connecting to 192.168.0.7…")
        XCTAssertNil(banner.subtitle)
    }

    func testStreamingShowsThePhoneAndMedianLatencyOnly() {
        let banner = StatusBanner(state: .streaming(fold, stream: stream, latency: latency), hasPairedPhones: true, now: now)

        XCTAssertEqual(banner.tone, .streaming)
        XCTAssertEqual(banner.title, "Galaxy Z Fold8")
        XCTAssertEqual(banner.subtitle, "Streaming · 34 ms")
        XCTAssertEqual(banner.action, .disconnect)
        XCTAssertEqual(banner.action.title, "Disconnect")
    }

    func testStreamingBeforeLatencyIsKnown() {
        let banner = StatusBanner(state: .streaming(fold, stream: stream, latency: nil), hasPairedPhones: true, now: now)

        XCTAssertEqual(banner.subtitle, "Streaming")
    }

    func testFailedShowsReasonAndRetryCountdown() {
        let state = ConnectionState.failed(.host(address), reason: "Connection refused", retryAt: now.addingTimeInterval(4.2))

        let banner = StatusBanner(state: state, hasPairedPhones: true, now: now)

        XCTAssertEqual(banner.tone, .failed)
        XCTAssertEqual(banner.title, "Waiting for 192.168.0.7")
        XCTAssertEqual(banner.subtitle, "Connection refused · Retrying in 5 s")
        XCTAssertEqual(banner.action, .stop)
    }

    func testWaitingForPairedPhonesPastRetryTime() {
        let state = ConnectionState.failed(.pairedPhones, reason: "No phone found", retryAt: now.addingTimeInterval(-1))

        let banner = StatusBanner(state: state, hasPairedPhones: true, now: now)

        XCTAssertEqual(banner.title, "Waiting for your phone")
        XCTAssertEqual(banner.subtitle, "No phone found · Retrying now")
    }

    func testToneFollowsEachState() {
        let states: [(ConnectionState, ConnectionTone)] = [
            (.idle, .idle),
            (.connecting(.pairedPhones), .searching),
            (.streaming(fold, stream: stream, latency: nil), .streaming),
            (.failed(.pairedPhones, reason: "x", retryAt: now), .failed),
        ]

        for (state, tone) in states {
            XCTAssertEqual(ConnectionTone(state: state), tone)
        }
    }
}

import Foundation
import TenderApplication
import TenderDomain
import XCTest
@testable import TenderPresentation

final class PairingPresentationTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 100_000)
    private let fold = PairedPhone(
        id: DeviceID(bytes: Data(repeating: 0xB0, count: 16))!,
        key: PairingKey(bytes: Data(repeating: 1, count: 32))!,
        name: "Fold"
    )
    private let invitation = PairingInvitation(
        macID: DeviceID(bytes: Data(repeating: 0xA0, count: 16))!,
        key: PairingKey(bytes: Data(repeating: 2, count: 32))!,
        macName: "Mac"
    )

    func testRouteText() {
        XCTAssertEqual(RouteText.text(for: .usb), "USB")
        XCTAssertEqual(RouteText.text(for: .address(ViewerEndpoint(host: "172.20.10.1"))), "172.20.10.1")
        XCTAssertEqual(RouteText.text(for: .address(ViewerEndpoint(host: "fd7a::1", port: 7421))), "[fd7a::1]:7421")
        XCTAssertEqual(RouteText.text(for: .service(name: "Fold", domain: "local.")), "Local network")
    }

    func testPhoneRowNeverConnected() {
        let row = PairedPhoneRow(phone: fold, state: .idle, now: now)

        XCTAssertEqual(row.name, "Fold")
        XCTAssertEqual(row.detail, "Never connected")
        XCTAssertFalse(row.isStreaming)
        XCTAssertTrue(row.offersConnect)
    }

    func testPhoneRowOffersConnectOnlyWhenSettled() {
        let failed = ConnectionState.failed(.pairedPhones, reason: "x", retryAt: now)

        XCTAssertTrue(PairedPhoneRow(phone: fold, state: failed, now: now).offersConnect)
        XCTAssertFalse(PairedPhoneRow(phone: fold, state: .connecting(.pairedPhones), now: now).offersConnect)
    }

    func testPhoneRowElapsedTime() {
        let cases: [(TimeInterval, String)] = [(30, "just now"), (300, "5 min ago"), (7_200, "2 h ago"), (3 * 86_400, "3 d ago")]
        for (ago, text) in cases {
            var phone = fold
            phone.lastConnected = now.addingTimeInterval(-ago)

            XCTAssertEqual(PairedPhoneRow(phone: phone, state: .idle, now: now).detail, "Last connected \(text)")
        }
    }

    func testStreamingPhoneRow() {
        let connected = ConnectedPhone(id: fold.id, name: "Fold", route: .usb)
        let state = ConnectionState.streaming(connected, stream: PixelSize(width: 2, height: 2), latency: nil)

        let row = PairedPhoneRow(phone: fold, state: state, now: now)

        XCTAssertTrue(row.isStreaming)
        XCTAssertFalse(row.offersConnect)
        XCTAssertEqual(row.detail, "Streaming")
    }

    func testRowsAreMostRecentFirst() {
        var older = fold
        older.lastConnected = now.addingTimeInterval(-100)
        let newer = PairedPhone(id: DeviceID(bytes: Data(repeating: 0xC0, count: 16))!, key: fold.key, name: "Tab", lastConnected: now)

        XCTAssertEqual(PairedPhoneRow.rows(for: [older, newer], state: .idle, now: now).map(\.name), ["Tab", "Fold"])
    }

    func testPromptWhileWaitingForAScan() {
        let prompt = PairingPrompt(invitation: invitation, newlyPaired: nil, state: .connecting(.pairedPhones))

        XCTAssertEqual(prompt.title, "Scan with your phone")
        XCTAssertTrue(prompt.showsCode)
        XCTAssertFalse(prompt.isDone)
    }

    func testPromptMentionsTheCurrentStream() {
        let connected = ConnectedPhone(id: fold.id, name: "Fold", route: .usb)
        let state = ConnectionState.streaming(connected, stream: PixelSize(width: 2, height: 2), latency: nil)

        let prompt = PairingPrompt(invitation: invitation, newlyPaired: nil, state: state)

        XCTAssertTrue(prompt.detail.contains("stream to Fold ends"))
    }

    func testPromptAfterPairing() {
        let prompt = PairingPrompt(invitation: nil, newlyPaired: fold, state: .idle)

        XCTAssertEqual(prompt.title, "Paired with Fold")
        XCTAssertFalse(prompt.showsCode)
        XCTAssertTrue(prompt.isDone)
    }
}

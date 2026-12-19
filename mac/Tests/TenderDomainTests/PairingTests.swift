import Foundation
import TenderDomain
import XCTest

final class PairingTests: XCTestCase {
    private let macID = DeviceID(hex: "a0a1a2a3a4a5a6a7a8a9aaabacadaeaf")!
    private let key = PairingKey(bytes: Data(0..<32))!

    func testDeviceIDHexRoundTrip() {
        XCTAssertEqual(macID.hex, "a0a1a2a3a4a5a6a7a8a9aaabacadaeaf")
        XCTAssertEqual(DeviceID(hex: "A0A1A2A3A4A5A6A7A8A9AAABACADAEAF"), macID)
    }

    func testRejectsMalformedIdentifiers() {
        ["", "a0", "a0a1a2a3a4a5a6a7a8a9aaabacadaeag", "a0a1a2a3a4a5a6a7a8a9aaabacadaeaf00", "a0a1a2a3a4a5a6a7a8a9aaabacadaea"].forEach {
            XCTAssertNil(DeviceID(hex: $0), $0)
        }
        XCTAssertNil(PairingKey(bytes: Data(count: 31)))
    }

    func testInvitationURI() {
        let invitation = PairingInvitation(macID: macID, key: key, macName: "Lee's MacBook Pro")

        XCTAssertEqual(
            invitation.uri,
            "tender://pair?v=2&mac=a0a1a2a3a4a5a6a7a8a9aaabacadaeaf&key=AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8&name=Lee%27s%20MacBook%20Pro"
        )
    }

    func testInvitationURIUsesBase64URLAndEncodesNonASCIINames() {
        let key = PairingKey(bytes: Data(repeating: 0xFB, count: 32))!

        let uri = PairingInvitation(macID: macID, key: key, macName: "이신성의 Mac&Co").uri

        XCTAssertTrue(uri.contains("key=-_v7-_v7-_v7-_v7-_v7-_v7-_v7-_v7-_v7-_v7-_s&"))
        XCTAssertTrue(uri.hasSuffix("name=%EC%9D%B4%EC%8B%A0%EC%84%B1%EC%9D%98%20Mac%26Co"))
    }

    func testCredentialsPreferTheKnownKeyThenPendingKeys() {
        let phone = DeviceID(bytes: Data(repeating: 1, count: 16))!
        let stranger = DeviceID(bytes: Data(repeating: 2, count: 16))!
        let pending = PairingKey(bytes: Data(repeating: 9, count: 32))!
        let credentials = LinkCredentials(macID: macID, knownKeys: [phone: key], pendingKeys: [pending])

        XCTAssertEqual(credentials.keys(for: phone), [key, pending])
        XCTAssertEqual(credentials.keys(for: stranger), [pending])
    }

    func testPairedPhoneCodableRoundTrip() throws {
        let phone = PairedPhone(
            id: macID,
            key: key,
            name: "Fold",
            addresses: [ViewerEndpoint(host: "100.64.0.2", port: 7421)],
            lastConnected: Date(timeIntervalSince1970: 1_000)
        )

        let decoded = try JSONDecoder().decode(PairedPhone.self, from: JSONEncoder().encode(phone))

        XCTAssertEqual(decoded, phone)
    }

    func testKeyDescriptionIsRedacted() {
        XCTAssertFalse(String(describing: key).contains("AAEC"))
    }

    func testLinkErrorsThatReachedThePhone() {
        XCTAssertTrue(LinkError.rejected(.unknownMac).reachedPhone)
        XCTAssertTrue(LinkError.badPhoneProof.reachedPhone)
        XCTAssertFalse(LinkError.unreachable("refused").reachedPhone)
        XCTAssertFalse(LinkError.timedOut.reachedPhone)
    }
}

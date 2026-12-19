import Foundation
import TenderDomain
import TenderProtocol
import XCTest
@testable import TenderAdapters

final class TCPViewerLinkTests: XCTestCase {
    private let key = PairingKey(bytes: Data(repeating: 0x11, count: 32))!
    private let macID = DeviceID(bytes: Data(repeating: 0xA0, count: 16))!
    private var phone: FakePhone?

    override func tearDown() {
        phone?.stop()
    }

    func testAuthenticatesThenStreamsSealedMessages() async throws {
        let link = try await makeLink(behavior: .accept, knownKeys: [FakePhone.deviceID: key])

        let authenticated = try await link.authenticate()
        XCTAssertEqual(authenticated, AuthenticatedPhone(phone: FakePhone.deviceID, key: key))
        let events = try link.open()

        var iterator = events.makeAsyncIterator()
        var received: [ViewerEvent] = []
        for _ in 0..<3 {
            let event = try await iterator.next()
            received.append(try XCTUnwrap(event))
        }
        XCTAssertEqual(received, [
            .screen(ViewerScreen(widthPixels: 2184, heightPixels: 1968, densityDpi: 374)),
            .phoneName("Galaxy Z Fold8"),
            .addresses([ViewerEndpoint(host: "192.168.0.10", port: 7420)]),
        ])

        try link.announceStream(PixelSize(width: 2184, height: 1968))
        try link.accept(EncodedFrame(payload: Data([0, 0, 0, 1, 0x65]), isKeyframe: true, presentationTime: 1))
        try await waitUntil { self.phone?.receivedMessages.count == 2 }
        XCTAssertEqual(phone?.receivedMessages, [
            .streamStart(widthPixels: 2184, heightPixels: 1968),
            .videoFrame(isKeyframe: true, presentationTimeMicros: 1_000_000, data: Data([0, 0, 0, 1, 0x65])),
        ])
        try link.close()
    }

    func testSendsNoProofUntilOpened() async throws {
        let link = try await makeLink(behavior: .accept, knownKeys: [FakePhone.deviceID: key])

        _ = try await link.authenticate()
        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertEqual(phone?.acceptedProof, false)
        try link.close()
    }

    func testRejectedProofEndsTheStreamWithTheReason() async throws {
        let link = try await makeLink(behavior: .refuseMacProof, knownKeys: [FakePhone.deviceID: key])
        _ = try await link.authenticate()

        do {
            for try await _ in try link.open() {}
            XCTFail("expected a rejection")
        } catch {
            XCTAssertEqual(error as? LinkError, .rejected(.badProof))
        }
    }

    func testPendingKeyAuthenticatesAnUnknownPhone() async throws {
        let link = try await makeLink(behavior: .accept, pendingKeys: [PairingKey(bytes: Data(repeating: 9, count: 32))!, key])

        let authenticated = try await link.authenticate()

        XCTAssertEqual(authenticated.key, key)
        try link.close()
    }

    func testRejectionCarriesTheReason() async throws {
        let link = try await makeLink(behavior: .reject(.unknownMac), knownKeys: [FakePhone.deviceID: key])

        await assertAuthenticationFails(link, with: .rejected(.unknownMac))
    }

    func testForgedPhoneProofIsRefused() async throws {
        let link = try await makeLink(behavior: .forgeProof, knownKeys: [FakePhone.deviceID: key])

        await assertAuthenticationFails(link, with: .badPhoneProof)
    }

    func testPhoneWithoutAKeyIsUnknown() async throws {
        let link = try await makeLink(behavior: .accept)

        await assertAuthenticationFails(link, with: .unknownPhone)
    }

    func testSilentPhoneTimesOut() async throws {
        let link = try await makeLink(behavior: .silent, knownKeys: [FakePhone.deviceID: key], timeout: 0.2)

        await assertAuthenticationFails(link, with: .timedOut)
    }

    func testRefusedConnectionIsUnreachable() async throws {
        let port = try await FakePhone(key: key, behavior: .accept).start()
        let link = try TCPViewerLink(
            route: .address(ViewerEndpoint(host: "127.0.0.1", port: port &+ 1)),
            credentials: LinkCredentials(macID: macID, knownKeys: [:], pendingKeys: []),
            random: SecureRandom()
        )

        do {
            _ = try await link.authenticate()
        } catch let error as LinkError {
            XCTAssertFalse(error.reachedPhone)
        } catch {
            XCTFail("unexpected \(error)")
        }
    }

    func testUnresolvableServiceGivesUpInsteadOfWaitingForever() async throws {
        let link = try TCPViewerLink(
            route: .service(name: "tender-missing-\(UUID().uuidString)", domain: "local."),
            credentials: LinkCredentials(macID: macID, knownKeys: [:], pendingKeys: []),
            random: SecureRandom()
        )
        let started = Date()

        do {
            _ = try await link.authenticate()
            XCTFail("expected authentication to fail")
        } catch let error as LinkError {
            XCTAssertFalse(error.reachedPhone)
        } catch {
            XCTFail("unexpected \(error)")
        }
        XCTAssertLessThan(Date().timeIntervalSince(started), 8)
    }

    func testRejectsPortZero() {
        XCTAssertThrowsError(try TCPViewerLink(
            route: .address(ViewerEndpoint(host: "127.0.0.1", port: 0)),
            credentials: LinkCredentials(macID: macID, knownKeys: [:], pendingKeys: []),
            random: SecureRandom()
        )) { error in
            XCTAssertEqual(error as? LinkError, .invalidPort(0))
        }
    }

    private func makeLink(
        behavior: FakePhone.Behavior,
        knownKeys: [DeviceID: PairingKey] = [:],
        pendingKeys: [PairingKey] = [],
        timeout: TimeInterval = TCPViewerLink.standardHandshakeTimeout
    ) async throws -> TCPViewerLink {
        let phone = try FakePhone(key: key, behavior: behavior)
        self.phone = phone
        let port = try await phone.start()
        return try TCPViewerLink(
            route: .address(ViewerEndpoint(host: "127.0.0.1", port: port)),
            credentials: LinkCredentials(macID: macID, knownKeys: knownKeys, pendingKeys: pendingKeys),
            random: SecureRandom(),
            handshakeTimeout: timeout
        )
    }

    private func assertAuthenticationFails(_ link: TCPViewerLink, with expected: LinkError, line: UInt = #line) async {
        do {
            _ = try await link.authenticate()
            XCTFail("expected \(expected)", line: line)
        } catch {
            XCTAssertEqual(error as? LinkError, expected, line: line)
        }
    }

    private func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<2_000 where !condition() {
            try await Task.sleep(nanoseconds: 1_000_000)
        }
        XCTAssertTrue(condition())
    }
}

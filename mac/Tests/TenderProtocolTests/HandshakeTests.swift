import Foundation
import XCTest
@testable import TenderProtocol

final class HandshakeTests: XCTestCase {
    private let handshake = MacHandshake(macID: Vectors.macID, macNonce: Vectors.macNonce)

    func testTranscriptMatchesVector() {
        let transcript = HandshakeCrypto.transcript(
            macID: Vectors.macID,
            deviceID: Vectors.deviceID,
            macNonce: Vectors.macNonce,
            phoneNonce: Vectors.phoneNonce
        )

        XCTAssertEqual(transcript, Vectors.transcript)
        XCTAssertEqual(transcript.count, 96)
    }

    func testProofsMatchVectors() {
        XCTAssertEqual(HandshakeCrypto.phoneProof(key: Vectors.pairingKey, transcript: Vectors.transcript), Vectors.phoneProof)
        XCTAssertEqual(HandshakeCrypto.macProof(key: Vectors.pairingKey, transcript: Vectors.transcript), Vectors.macProof)
    }

    func testSessionKeysMatchVectors() {
        let keys = HandshakeCrypto.sessionKeys(key: Vectors.pairingKey, macNonce: Vectors.macNonce, phoneNonce: Vectors.phoneNonce)

        XCTAssertEqual(keys.macToPhone, Vectors.macToPhoneKey)
        XCTAssertEqual(keys.phoneToMac, Vectors.phoneToMacKey)
    }

    func testHelloReproducesVector() throws {
        XCTAssertEqual(MessageEncoder.encode(handshake.hello), try Vectors.message(named: "auth_hello"))
    }

    func testAnswersChallengeWithProofVector() throws {
        let outcome = try handshake.answer(try challenge()) { _ in [Vectors.pairingKey] }

        XCTAssertEqual(MessageEncoder.encode(outcome.proof), try Vectors.message(named: "auth_proof"))
        XCTAssertEqual(outcome.deviceID, Vectors.deviceID)
        XCTAssertEqual(outcome.key, Vectors.pairingKey)
    }

    func testLooksUpKeysForTheChallengingDevice() throws {
        var askedFor: Data?

        _ = try handshake.answer(try challenge()) { deviceID in
            askedFor = deviceID
            return [Vectors.pairingKey]
        }

        XCTAssertEqual(askedFor, Vectors.deviceID)
    }

    func testPicksTheMatchingKeyAmongPendingKeys() throws {
        let other = Data(repeating: 0xEE, count: 32)

        let outcome = try handshake.answer(try challenge()) { _ in [other, Vectors.pairingKey] }

        XCTAssertEqual(outcome.key, Vectors.pairingKey)
    }

    func testRejectsBadPhoneProof() throws {
        var tampered = Vectors.phoneProof
        tampered[0] ^= 0x01
        let reply = TenderMessage.authChallenge(deviceID: Vectors.deviceID, phoneNonce: Vectors.phoneNonce, phoneProof: tampered)

        XCTAssertThrowsError(try handshake.answer(reply) { _ in [Vectors.pairingKey] }) { error in
            XCTAssertEqual(error as? HandshakeError, .badPhoneProof)
        }
    }

    func testRejectsChallengeUnderTheWrongKey() throws {
        XCTAssertThrowsError(try handshake.answer(try challenge()) { _ in [Data(repeating: 1, count: 32)] }) { error in
            XCTAssertEqual(error as? HandshakeError, .badPhoneProof)
        }
    }

    func testUnknownPhoneWithoutKeys() throws {
        XCTAssertThrowsError(try handshake.answer(try challenge()) { _ in [] }) { error in
            XCTAssertEqual(error as? HandshakeError, .unknownPhone(deviceID: Vectors.deviceID))
        }
    }

    func testSurfacesRejectionReason() throws {
        let rejected = try XCTUnwrap(MessageDecoder.decodeSingle(Vectors.message(named: "auth_rejected")))

        XCTAssertThrowsError(try handshake.answer(rejected) { _ in [] }) { error in
            XCTAssertEqual(error as? HandshakeError, .rejected(.badProof))
        }
    }

    func testVersion1PhoneIsRecognized() {
        let hello = TenderMessage.hello(protocolVersion: 1, widthPixels: 1, heightPixels: 1, densityDpi: 1)

        XCTAssertThrowsError(try handshake.answer(hello) { _ in [] }) { error in
            XCTAssertEqual(error as? HandshakeError, .phoneSpeaksVersion1)
        }
    }

    func testConstantTimeEquals() {
        XCTAssertTrue(HandshakeCrypto.constantTimeEquals(Data([1, 2, 3]), Data([1, 2, 3])))
        XCTAssertFalse(HandshakeCrypto.constantTimeEquals(Data([1, 2, 3]), Data([1, 2, 4])))
        XCTAssertFalse(HandshakeCrypto.constantTimeEquals(Data([1, 2, 3]), Data([1, 2])))
    }

    private func challenge() throws -> TenderMessage {
        try XCTUnwrap(MessageDecoder.decodeSingle(Vectors.message(named: "auth_challenge")))
    }
}

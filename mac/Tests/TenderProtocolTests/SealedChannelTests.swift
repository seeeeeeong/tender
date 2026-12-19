import Foundation
import XCTest
@testable import TenderProtocol

final class SealedChannelTests: XCTestCase {
    func testSealedVectorsOpenToTheirInnerMessages() throws {
        XCTAssertEqual(Vectors.sealed.count, 2)
        for entry in Vectors.sealed {
            let name = entry["vector"] as! String
            let counter = UInt64(entry["counter"] as! Int)
            let direction = try direction(of: entry)
            var opener = MessageOpener(key: key(for: direction), direction: direction, counter: counter)

            let opened = try opener.open(try decode(name))

            XCTAssertEqual(opened, try decode(entry["inner"] as! String), name)
        }
    }

    func testSealingWithTheVectorCounterReproducesTheVector() throws {
        for entry in Vectors.sealed {
            let name = entry["vector"] as! String
            let direction = try direction(of: entry)
            var sealer = MessageSealer(key: key(for: direction), direction: direction, counter: UInt64(entry["counter"] as! Int))

            let sealed = try sealer.seal(try decode(entry["inner"] as! String))

            XCTAssertEqual(MessageEncoder.encode(sealed), try Vectors.message(named: name), name)
        }
    }

    func testCountersAdvanceOnBothSides() throws {
        var sealer = MessageSealer(key: Vectors.macToPhoneKey, direction: .macToPhone)
        var opener = MessageOpener(key: Vectors.macToPhoneKey, direction: .macToPhone)
        let messages: [TenderMessage] = [.keyframeRequest, .deviceName("Fold"), .streamStart(widthPixels: 2, heightPixels: 4)]

        let sealed = try messages.map { try sealer.seal($0) }

        XCTAssertEqual(sealed.map(counter), [0, 1, 2])
        XCTAssertEqual(try sealed.map { try opener.open($0) }, messages)
    }

    func testRejectsTamperedCiphertext() throws {
        guard case let .sealed(counter, ciphertext, tag) = try decode("sealed_keyframe_request") else {
            return XCTFail("not sealed")
        }
        var tampered = ciphertext
        tampered[0] ^= 0x80
        var opener = MessageOpener(key: Vectors.phoneToMacKey, direction: .phoneToMac, counter: 7)

        XCTAssertThrowsError(try opener.open(.sealed(counter: counter, ciphertext: tampered, tag: tag))) { error in
            XCTAssertEqual(error as? SealedChannelError, .authenticationFailed)
        }
    }

    func testRejectsTamperedTag() throws {
        guard case let .sealed(counter, ciphertext, tag) = try decode("sealed_keyframe_request") else {
            return XCTFail("not sealed")
        }
        var tampered = tag
        tampered[15] ^= 0x01
        var opener = MessageOpener(key: Vectors.phoneToMacKey, direction: .phoneToMac, counter: 7)

        XCTAssertThrowsError(try opener.open(.sealed(counter: counter, ciphertext: ciphertext, tag: tampered))) { error in
            XCTAssertEqual(error as? SealedChannelError, .authenticationFailed)
        }
    }

    func testRejectsOutOfOrderCounter() throws {
        var opener = MessageOpener(key: Vectors.phoneToMacKey, direction: .phoneToMac, counter: 6)

        XCTAssertThrowsError(try opener.open(try decode("sealed_keyframe_request"))) { error in
            XCTAssertEqual(error as? SealedChannelError, .unexpectedCounter(expected: 6, received: 7))
        }
    }

    func testRejectsReplay() throws {
        var opener = MessageOpener(key: Vectors.phoneToMacKey, direction: .phoneToMac, counter: 7)
        let sealed = try decode("sealed_keyframe_request")
        _ = try opener.open(sealed)

        XCTAssertThrowsError(try opener.open(sealed)) { error in
            XCTAssertEqual(error as? SealedChannelError, .unexpectedCounter(expected: 8, received: 7))
        }
    }

    func testRejectsMessageSealedForTheOtherDirection() throws {
        var opener = MessageOpener(key: Vectors.phoneToMacKey, direction: .macToPhone, counter: 7)

        XCTAssertThrowsError(try opener.open(try decode("sealed_keyframe_request"))) { error in
            XCTAssertEqual(error as? SealedChannelError, .authenticationFailed)
        }
    }

    func testRejectsPlainMessage() {
        var opener = MessageOpener(key: Vectors.phoneToMacKey, direction: .phoneToMac)

        XCTAssertThrowsError(try opener.open(.keyframeRequest)) { error in
            XCTAssertEqual(error as? SealedChannelError, .notSealed)
        }
    }

    func testHandshakeOutcomeTalksToThePhoneSide() throws {
        let challenge = try XCTUnwrap(MessageDecoder.decodeSingle(Vectors.message(named: "auth_challenge")))
        let outcome = try MacHandshake(macID: Vectors.macID, macNonce: Vectors.macNonce).answer(challenge) { _ in [Vectors.pairingKey] }
        var sealer = outcome.sealer
        var opener = outcome.opener
        var phoneOpener = MessageOpener(key: Vectors.macToPhoneKey, direction: .macToPhone)
        var phoneSealer = MessageSealer(key: Vectors.phoneToMacKey, direction: .phoneToMac)

        let toPhone = try sealer.seal(.streamStart(widthPixels: 2184, heightPixels: 1968))
        let toMac = try phoneSealer.seal(.deviceName("Galaxy Z Fold8"))

        XCTAssertEqual(MessageEncoder.encode(toPhone), try Vectors.message(named: "sealed_stream_start"))
        XCTAssertEqual(try phoneOpener.open(toPhone), .streamStart(widthPixels: 2184, heightPixels: 1968))
        XCTAssertEqual(try opener.open(toMac), .deviceName("Galaxy Z Fold8"))
    }

    private func decode(_ name: String) throws -> TenderMessage {
        try XCTUnwrap(MessageDecoder.decodeSingle(Vectors.message(named: name)))
    }

    private func direction(of entry: [String: Any]) throws -> SealingDirection {
        switch entry["direction"] as? String {
        case "macToPhone": return .macToPhone
        case "phoneToMac": return .phoneToMac
        default: throw XCTSkip("unknown direction")
        }
    }

    private func key(for direction: SealingDirection) -> Data {
        direction == .macToPhone ? Vectors.macToPhoneKey : Vectors.phoneToMacKey
    }

    private func counter(of message: TenderMessage) -> UInt64? {
        guard case let .sealed(counter, _, _) = message else {
            return nil
        }
        return counter
    }
}

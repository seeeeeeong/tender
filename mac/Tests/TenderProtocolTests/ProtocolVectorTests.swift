import Foundation
import XCTest
@testable import TenderProtocol

final class ProtocolVectorTests: XCTestCase {
    private static let expectations: [String: TenderMessage] = [
        "hello": .hello(protocolVersion: 1, widthPixels: 2184, heightPixels: 1968, densityDpi: 374),
        "screen_changed": .screenChanged(widthPixels: 2520, heightPixels: 1080, densityDpi: 374),
        "stream_start": .streamStart(widthPixels: 2184, heightPixels: 1968),
        "frame_rendered": .frameRendered(presentationTimeMicros: 1_000_000),
        "keyframe_request": .keyframeRequest,
        "pointer": .pointer(action: 1, x: 32768, y: 16384),
        "scroll": .scroll(x: 32768, y: 32768, deltaX: -10, deltaY: 40),
        "text_input": .textInput("한abc"),
        "key_input": .keyInput(key: 2, modifiers: 9),
        "video_frame": .videoFrame(
            isKeyframe: true,
            presentationTimeMicros: 1_000_000,
            data: Data([0x00, 0x00, 0x00, 0x01, 0x65])
        ),
        "addresses": .addresses(port: 7420, entries: [
            Data([192, 168, 0, 10]),
            Data([0xFD, 0x7A, 0x11, 0x5C, 0xA1, 0xE0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1]),
        ]),
        "device_name": .deviceName("Galaxy Z Fold8"),
        "navigate": .navigate(direction: 1),
        "auth_hello": .authHello(protocolVersion: 2, macID: Vectors.macID, macNonce: Vectors.macNonce),
        "auth_challenge": .authChallenge(deviceID: Vectors.deviceID, phoneNonce: Vectors.phoneNonce, phoneProof: Vectors.phoneProof),
        "auth_proof": .authProof(macProof: Vectors.macProof),
        "auth_rejected": .authRejected(reason: RejectionReason.badProof.rawValue),
        "sealed_stream_start": .sealed(
            counter: 0,
            ciphertext: Vectors.hex("75b9e74980fb4428fd97a64206"),
            tag: Vectors.hex("a8c4daed5cf5bd8f758d6fec84a2732b")
        ),
        "sealed_keyframe_request": .sealed(
            counter: 7,
            ciphertext: Vectors.hex("9ccc5329ef"),
            tag: Vectors.hex("5b848837d766d8ad11a92bbaeadbb061")
        ),
    ]

    func testEveryVectorDecodesToExpectedMessage() throws {
        let files = try FileManager.default.contentsOfDirectory(atPath: Vectors.directory.path)
            .filter { $0.hasSuffix(".hex") }
        XCTAssertEqual(Set(files.map { String($0.dropLast(4)) }), Set(Self.expectations.keys))
        for (name, expected) in Self.expectations {
            var decoder = MessageDecoder()
            XCTAssertEqual(try decoder.append(try Vectors.message(named: name)), [expected], name)
        }
    }

    func testEncodingReproducesEveryVector() throws {
        for (name, message) in Self.expectations {
            XCTAssertEqual(MessageEncoder.encode(message), try Vectors.message(named: name), name)
        }
    }

    func testDecodesMessagesSplitAcrossChunks() throws {
        let bytes = try Vectors.message(named: "hello") + Vectors.message(named: "video_frame")
        var decoder = MessageDecoder()
        var decoded = [TenderMessage]()

        for byte in bytes {
            decoded += try decoder.append(Data([byte]))
        }

        XCTAssertEqual(decoded, [Self.expectations["hello"], Self.expectations["video_frame"]])
    }

    func testSkipsUnknownMessageTypes() throws {
        let unknown = Data([0x7F, 0, 0, 0, 2, 0xAB, 0xCD])
        var decoder = MessageDecoder()

        let decoded = try decoder.append(unknown + Vectors.message(named: "stream_start"))

        XCTAssertEqual(decoded, [Self.expectations["stream_start"]])
    }

    func testSkipsReservedMessageTypes() throws {
        let reserved = Data([0x0B, 0, 0, 0, 4, 0xFF, 0xF6, 0x00, 0x28, 0x0C, 0, 0, 0, 1, 0x01, 0x0D, 0, 0, 0, 0])
        var decoder = MessageDecoder()

        let decoded = try decoder.append(reserved + Vectors.message(named: "navigate"))

        XCTAssertEqual(decoded, [Self.expectations["navigate"]])
    }

    func testDecodesEmptyTextInput() throws {
        var decoder = MessageDecoder()

        XCTAssertEqual(try decoder.append(Data([0x07, 0, 0, 0, 0])), [.textInput("")])
    }

    func testRejectsInvalidUTF8TextInput() {
        var decoder = MessageDecoder()

        XCTAssertThrowsError(try decoder.append(Data([0x07, 0, 0, 0, 2, 0xC3, 0x28]))) { error in
            XCTAssertEqual(error as? MessageDecoderError, .malformedPayload(type: 0x07))
        }
    }

    func testRejectsTruncatedInputMessages() {
        let truncated: [(UInt8, [UInt8])] = [
            (0x05, [1, 0x80, 0x00, 0x40]),
            (0x06, [0x80, 0x00, 0x80, 0x00, 0, 0, 0, 1, 0, 0, 0]),
            (0x08, [2]),
        ]
        for (type, payload) in truncated {
            var decoder = MessageDecoder()
            let message = Data([type, 0, 0, 0, UInt8(payload.count)] + payload)

            XCTAssertThrowsError(try decoder.append(message)) { error in
                XCTAssertEqual(error as? MessageDecoderError, .malformedPayload(type: type))
            }
        }
    }

    func testRejectsAddressWithUnknownFamily() {
        var decoder = MessageDecoder()

        XCTAssertThrowsError(try decoder.append(Data([0x09, 0, 0, 0, 8, 0x1C, 0xFC, 1, 5, 1, 2, 3, 4]))) { error in
            XCTAssertEqual(error as? MessageDecoderError, .malformedPayload(type: 0x09))
        }
    }

    func testRejectsTruncatedAddressList() {
        var decoder = MessageDecoder()

        XCTAssertThrowsError(try decoder.append(Data([0x09, 0, 0, 0, 6, 0x1C, 0xFC, 2, 4, 1, 2]))) { error in
            XCTAssertEqual(error as? MessageDecoderError, .malformedPayload(type: 0x09))
        }
    }

    func testRejectsTruncatedHandshakeMessages() {
        for type: UInt8 in [0x20, 0x21, 0x22, 0x23, 0x30] {
            var decoder = MessageDecoder()

            XCTAssertThrowsError(try decoder.append(Data([type, 0, 0, 0, 0]))) { error in
                XCTAssertEqual(error as? MessageDecoderError, .malformedPayload(type: type))
            }
        }
    }

    func testDecodeSingleRejectsTrailingBytes() throws {
        let bytes = try Vectors.message(named: "keyframe_request") + Data([0x04])

        XCTAssertThrowsError(try MessageDecoder.decodeSingle(bytes)) { error in
            XCTAssertEqual(error as? MessageDecoderError, .incompleteMessage)
        }
    }

    func testRejectsOversizedPayload() {
        var decoder = MessageDecoder()

        XCTAssertThrowsError(try decoder.append(Data([0x11, 0x00, 0x80, 0x00, 0x01]))) { error in
            XCTAssertEqual(error as? MessageDecoderError, .payloadTooLarge(8 * 1024 * 1024 + 1))
        }
    }
}

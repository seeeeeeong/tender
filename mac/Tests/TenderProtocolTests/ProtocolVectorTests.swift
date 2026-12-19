import Foundation
import XCTest
@testable import TenderProtocol

final class ProtocolVectorTests: XCTestCase {
    private static let vectorsDirectory = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .appendingPathComponent("../../../protocol-vectors")
        .standardizedFileURL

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
    ]

    func testEveryVectorDecodesToExpectedMessage() throws {
        let files = try FileManager.default.contentsOfDirectory(atPath: Self.vectorsDirectory.path)
            .filter { $0.hasSuffix(".hex") }
        XCTAssertEqual(Set(files.map { String($0.dropLast(4)) }), Set(Self.expectations.keys))
        for (name, expected) in Self.expectations {
            var decoder = MessageDecoder()
            XCTAssertEqual(try decoder.append(try Self.vector(named: name)), [expected], name)
        }
    }

    func testEncodingReproducesEveryVector() throws {
        for (name, message) in Self.expectations {
            XCTAssertEqual(MessageEncoder.encode(message), try Self.vector(named: name), name)
        }
    }

    func testDecodesMessagesSplitAcrossChunks() throws {
        let bytes = try Self.vector(named: "hello") + Self.vector(named: "video_frame")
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

        let decoded = try decoder.append(unknown + Self.vector(named: "stream_start"))

        XCTAssertEqual(decoded, [Self.expectations["stream_start"]])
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

    func testRejectsOversizedPayload() {
        var decoder = MessageDecoder()

        XCTAssertThrowsError(try decoder.append(Data([0x11, 0x00, 0x80, 0x00, 0x01]))) { error in
            XCTAssertEqual(error as? MessageDecoderError, .payloadTooLarge(8 * 1024 * 1024 + 1))
        }
    }

    private static func vector(named name: String) throws -> Data {
        let text = try String(contentsOf: vectorsDirectory.appendingPathComponent("\(name).hex"), encoding: .utf8)
        let digits = Array(text.filter(\.isHexDigit))
        return Data(stride(from: 0, to: digits.count, by: 2).map { UInt8(String(digits[$0...$0 + 1]), radix: 16)! })
    }
}

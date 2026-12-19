import Foundation

public enum MessageDecoderError: Error, Equatable {
    case payloadTooLarge(Int)
    case malformedPayload(type: UInt8)
    case incompleteMessage
}

public struct MessageDecoder {
    private static let headerLength = 5

    private var buffer = [UInt8]()

    public init() {}

    public mutating func append(_ data: Data) throws -> [TenderMessage] {
        buffer.append(contentsOf: data)
        var messages = [TenderMessage]()
        var offset = 0
        while buffer.count - offset >= Self.headerLength {
            var header = ByteReader(buffer[offset..<offset + Self.headerLength])
            let type = header.readUInt8()
            let length = Int(header.readUInt32())
            guard length <= TenderMessage.maxPayloadLength else {
                throw MessageDecoderError.payloadTooLarge(length)
            }
            let payloadStart = offset + Self.headerLength
            guard buffer.count - payloadStart >= length else {
                break
            }
            if let message = try Self.decode(type: type, payload: buffer[payloadStart..<payloadStart + length]) {
                messages.append(message)
            }
            offset = payloadStart + length
        }
        buffer.removeFirst(offset)
        return messages
    }

    public static func decodeSingle(_ data: Data) throws -> TenderMessage? {
        var decoder = MessageDecoder()
        let messages = try decoder.append(data)
        guard decoder.buffer.isEmpty, messages.count <= 1 else {
            throw MessageDecoderError.incompleteMessage
        }
        return messages.first
    }

    private static func decode(type rawType: UInt8, payload: ArraySlice<UInt8>) throws -> TenderMessage? {
        guard let type = MessageType(rawValue: rawType) else {
            return nil
        }
        var reader = ByteReader(payload)
        guard reader.remaining >= minimumPayloadLength(of: type) else {
            throw MessageDecoderError.malformedPayload(type: rawType)
        }
        switch type {
        case .hello:
            return .hello(
                protocolVersion: reader.readUInt8(),
                widthPixels: reader.readUInt32(),
                heightPixels: reader.readUInt32(),
                densityDpi: reader.readUInt32()
            )
        case .screenChanged:
            return .screenChanged(
                widthPixels: reader.readUInt32(),
                heightPixels: reader.readUInt32(),
                densityDpi: reader.readUInt32()
            )
        case .frameRendered:
            return .frameRendered(presentationTimeMicros: reader.readUInt64())
        case .keyframeRequest:
            return .keyframeRequest
        case .pointer:
            return .pointer(action: reader.readUInt8(), x: reader.readUInt16(), y: reader.readUInt16())
        case .scroll:
            return .scroll(
                x: reader.readUInt16(),
                y: reader.readUInt16(),
                deltaX: Int32(bitPattern: reader.readUInt32()),
                deltaY: Int32(bitPattern: reader.readUInt32())
            )
        case .textInput:
            guard let text = String(bytes: reader.readRemaining(), encoding: .utf8) else {
                throw MessageDecoderError.malformedPayload(type: rawType)
            }
            return .textInput(text)
        case .keyInput:
            return .keyInput(key: reader.readUInt8(), modifiers: reader.readUInt8())
        case .addresses:
            return try addresses(from: &reader, rawType: rawType)
        case .deviceName:
            guard let name = String(bytes: reader.readRemaining(), encoding: .utf8) else {
                throw MessageDecoderError.malformedPayload(type: rawType)
            }
            return .deviceName(name)
        case .pointerDelta:
            return .pointerDelta(
                deltaX: Int16(bitPattern: reader.readUInt16()),
                deltaY: Int16(bitPattern: reader.readUInt16())
            )
        case .cursorButton:
            return .cursorButton(action: reader.readUInt8())
        case .cursorScroll:
            return .cursorScroll(
                deltaX: Int32(bitPattern: reader.readUInt32()),
                deltaY: Int32(bitPattern: reader.readUInt32())
            )
        case .navigate:
            return .navigate(direction: reader.readUInt8())
        case .streamStart:
            return .streamStart(widthPixels: reader.readUInt32(), heightPixels: reader.readUInt32())
        case .videoFrame:
            return .videoFrame(
                isKeyframe: reader.readUInt8() & 0x01 == 0x01,
                presentationTimeMicros: reader.readUInt64(),
                data: reader.readRemaining()
            )
        case .authHello:
            return .authHello(
                protocolVersion: reader.readUInt8(),
                macID: reader.read(count: TenderMessage.identifierLength),
                macNonce: reader.read(count: TenderMessage.nonceLength)
            )
        case .authChallenge:
            return .authChallenge(
                deviceID: reader.read(count: TenderMessage.identifierLength),
                phoneNonce: reader.read(count: TenderMessage.nonceLength),
                phoneProof: reader.read(count: TenderMessage.proofLength)
            )
        case .authProof:
            return .authProof(macProof: reader.read(count: TenderMessage.proofLength))
        case .authRejected:
            return .authRejected(reason: reader.readUInt8())
        case .sealed:
            let counter = reader.readUInt64()
            let ciphertext = reader.read(count: reader.remaining - TenderMessage.tagLength)
            return .sealed(counter: counter, ciphertext: ciphertext, tag: reader.readRemaining())
        }
    }

    private static func addresses(from reader: inout ByteReader, rawType: UInt8) throws -> TenderMessage {
        let port = reader.readUInt16()
        let count = Int(reader.readUInt8())
        var entries = [Data]()
        for _ in 0..<count {
            guard reader.remaining >= 1 else {
                throw MessageDecoderError.malformedPayload(type: rawType)
            }
            let length: Int
            switch reader.readUInt8() {
            case 4: length = 4
            case 6: length = 16
            default: throw MessageDecoderError.malformedPayload(type: rawType)
            }
            guard reader.remaining >= length else {
                throw MessageDecoderError.malformedPayload(type: rawType)
            }
            entries.append(reader.read(count: length))
        }
        return .addresses(port: port, entries: entries)
    }

    private static func minimumPayloadLength(of type: MessageType) -> Int {
        switch type {
        case .hello: 13
        case .screenChanged: 12
        case .frameRendered: 8
        case .keyframeRequest: 0
        case .pointer: 5
        case .scroll: 12
        case .textInput: 0
        case .keyInput: 2
        case .addresses: 3
        case .deviceName: 0
        case .pointerDelta: 4
        case .cursorButton: 1
        case .cursorScroll: 8
        case .navigate: 1
        case .streamStart: 8
        case .videoFrame: 9
        case .authHello: 1 + TenderMessage.identifierLength + TenderMessage.nonceLength
        case .authChallenge: TenderMessage.identifierLength + TenderMessage.nonceLength + TenderMessage.proofLength
        case .authProof: TenderMessage.proofLength
        case .authRejected: 1
        case .sealed: 8 + TenderMessage.tagLength
        }
    }
}

struct ByteReader {
    private let bytes: ArraySlice<UInt8>
    private var index: Int

    init(_ bytes: ArraySlice<UInt8>) {
        self.bytes = bytes
        index = bytes.startIndex
    }

    var remaining: Int { bytes.endIndex - index }

    mutating func readUInt8() -> UInt8 {
        defer { index += 1 }
        return bytes[index]
    }

    mutating func readUInt16() -> UInt16 {
        readBigEndian(byteCount: 2)
    }

    mutating func readUInt32() -> UInt32 {
        readBigEndian(byteCount: 4)
    }

    mutating func readUInt64() -> UInt64 {
        readBigEndian(byteCount: 8)
    }

    mutating func read(count: Int) -> Data {
        defer { index += count }
        return Data(bytes[index..<index + count])
    }

    mutating func readRemaining() -> Data {
        defer { index = bytes.endIndex }
        return Data(bytes[index...])
    }

    private mutating func readBigEndian<Value: FixedWidthInteger>(byteCount: Int) -> Value {
        defer { index += byteCount }
        return bytes[index..<index + byteCount].reduce(0) { ($0 << 8) | Value($1) }
    }
}

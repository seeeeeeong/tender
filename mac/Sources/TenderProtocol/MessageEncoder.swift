import Foundation

public enum MessageEncoder {
    public static func encode(_ message: TenderMessage) -> Data {
        var payload = ByteWriter()
        let type: MessageType
        switch message {
        case let .hello(protocolVersion, widthPixels, heightPixels, densityDpi):
            type = .hello
            payload.write(protocolVersion)
            payload.write(widthPixels)
            payload.write(heightPixels)
            payload.write(densityDpi)
        case let .screenChanged(widthPixels, heightPixels, densityDpi):
            type = .screenChanged
            payload.write(widthPixels)
            payload.write(heightPixels)
            payload.write(densityDpi)
        case let .frameRendered(presentationTimeMicros):
            type = .frameRendered
            payload.write(presentationTimeMicros)
        case .keyframeRequest:
            type = .keyframeRequest
        case let .pointer(action, x, y):
            type = .pointer
            payload.write(action)
            payload.write(x)
            payload.write(y)
        case let .scroll(x, y, deltaX, deltaY):
            type = .scroll
            payload.write(x)
            payload.write(y)
            payload.write(UInt32(bitPattern: deltaX))
            payload.write(UInt32(bitPattern: deltaY))
        case let .textInput(text):
            type = .textInput
            payload.write(Data(text.utf8))
        case let .keyInput(key, modifiers):
            type = .keyInput
            payload.write(key)
            payload.write(modifiers)
        case let .addresses(port, entries):
            type = .addresses
            payload.write(port)
            payload.write(UInt8(entries.count))
            for entry in entries {
                payload.write(UInt8(entry.count == 4 ? 4 : 6))
                payload.write(entry)
            }
        case let .deviceName(name):
            type = .deviceName
            payload.write(Data(name.utf8))
        case let .pointerDelta(deltaX, deltaY):
            type = .pointerDelta
            payload.write(UInt16(bitPattern: deltaX))
            payload.write(UInt16(bitPattern: deltaY))
        case let .cursorButton(action):
            type = .cursorButton
            payload.write(action)
        case let .cursorScroll(deltaX, deltaY):
            type = .cursorScroll
            payload.write(UInt32(bitPattern: deltaX))
            payload.write(UInt32(bitPattern: deltaY))
        case let .navigate(direction):
            type = .navigate
            payload.write(direction)
        case let .streamStart(widthPixels, heightPixels):
            type = .streamStart
            payload.write(widthPixels)
            payload.write(heightPixels)
        case let .videoFrame(isKeyframe, presentationTimeMicros, data):
            type = .videoFrame
            payload.write(UInt8(isKeyframe ? 1 : 0))
            payload.write(presentationTimeMicros)
            payload.write(data)
        case let .authHello(protocolVersion, macID, macNonce):
            type = .authHello
            payload.write(protocolVersion)
            payload.write(macID)
            payload.write(macNonce)
        case let .authChallenge(deviceID, phoneNonce, phoneProof):
            type = .authChallenge
            payload.write(deviceID)
            payload.write(phoneNonce)
            payload.write(phoneProof)
        case let .authProof(macProof):
            type = .authProof
            payload.write(macProof)
        case let .authRejected(reason):
            type = .authRejected
            payload.write(reason)
        case let .sealed(counter, ciphertext, tag):
            type = .sealed
            payload.write(counter)
            payload.write(ciphertext)
            payload.write(tag)
        }
        var frame = ByteWriter()
        frame.write(type.rawValue)
        frame.write(UInt32(payload.data.count))
        frame.write(payload.data)
        return frame.data
    }
}

struct ByteWriter {
    private(set) var data = Data()

    mutating func write(_ value: UInt8) {
        data.append(value)
    }

    mutating func write(_ value: UInt16) {
        withUnsafeBytes(of: value.bigEndian) { data.append(contentsOf: $0) }
    }

    mutating func write(_ value: UInt32) {
        withUnsafeBytes(of: value.bigEndian) { data.append(contentsOf: $0) }
    }

    mutating func write(_ value: UInt64) {
        withUnsafeBytes(of: value.bigEndian) { data.append(contentsOf: $0) }
    }

    mutating func write(_ bytes: Data) {
        data.append(bytes)
    }
}

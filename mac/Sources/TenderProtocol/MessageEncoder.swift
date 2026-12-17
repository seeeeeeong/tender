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
        case let .streamStart(widthPixels, heightPixels):
            type = .streamStart
            payload.write(widthPixels)
            payload.write(heightPixels)
        case let .videoFrame(isKeyframe, presentationTimeMicros, data):
            type = .videoFrame
            payload.write(UInt8(isKeyframe ? 1 : 0))
            payload.write(presentationTimeMicros)
            payload.write(data)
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

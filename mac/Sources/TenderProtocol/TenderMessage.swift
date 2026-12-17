import Foundation

public enum TenderMessage: Equatable, Sendable {
    case hello(protocolVersion: UInt8, widthPixels: UInt32, heightPixels: UInt32, densityDpi: UInt32)
    case screenChanged(widthPixels: UInt32, heightPixels: UInt32, densityDpi: UInt32)
    case frameRendered(presentationTimeMicros: UInt64)
    case keyframeRequest
    case streamStart(widthPixels: UInt32, heightPixels: UInt32)
    case videoFrame(isKeyframe: Bool, presentationTimeMicros: UInt64, data: Data)

    public static let protocolVersion: UInt8 = 1
    public static let maxPayloadLength = 8 * 1024 * 1024
}

enum MessageType: UInt8 {
    case hello = 0x01
    case screenChanged = 0x02
    case frameRendered = 0x03
    case keyframeRequest = 0x04
    case streamStart = 0x10
    case videoFrame = 0x11
}

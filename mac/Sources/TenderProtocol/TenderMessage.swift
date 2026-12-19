import Foundation

public enum TenderMessage: Equatable, Sendable {
    case hello(protocolVersion: UInt8, widthPixels: UInt32, heightPixels: UInt32, densityDpi: UInt32)
    case screenChanged(widthPixels: UInt32, heightPixels: UInt32, densityDpi: UInt32)
    case frameRendered(presentationTimeMicros: UInt64)
    case keyframeRequest
    case pointer(action: UInt8, x: UInt16, y: UInt16)
    case scroll(x: UInt16, y: UInt16, deltaX: Int32, deltaY: Int32)
    case textInput(String)
    case keyInput(key: UInt8, modifiers: UInt8)
    case addresses(port: UInt16, entries: [Data])
    case deviceName(String)
    case pointerDelta(deltaX: Int16, deltaY: Int16)
    case cursorButton(action: UInt8)
    case cursorScroll(deltaX: Int32, deltaY: Int32)
    case navigate(direction: UInt8)
    case streamStart(widthPixels: UInt32, heightPixels: UInt32)
    case videoFrame(isKeyframe: Bool, presentationTimeMicros: UInt64, data: Data)
    case authHello(protocolVersion: UInt8, macID: Data, macNonce: Data)
    case authChallenge(deviceID: Data, phoneNonce: Data, phoneProof: Data)
    case authProof(macProof: Data)
    case authRejected(reason: UInt8)
    case sealed(counter: UInt64, ciphertext: Data, tag: Data)

    public static let protocolVersion: UInt8 = 2
    public static let maxPayloadLength = 8 * 1024 * 1024
    public static let identifierLength = 16
    public static let nonceLength = 32
    public static let proofLength = 32
    public static let tagLength = 16
}

public enum RejectionReason: UInt8, Sendable {
    case unknownMac = 1
    case badProof = 2
    case unsupportedVersion = 3
}

enum MessageType: UInt8 {
    case hello = 0x01
    case screenChanged = 0x02
    case frameRendered = 0x03
    case keyframeRequest = 0x04
    case pointer = 0x05
    case scroll = 0x06
    case textInput = 0x07
    case keyInput = 0x08
    case addresses = 0x09
    case deviceName = 0x0A
    case pointerDelta = 0x0B
    case cursorButton = 0x0C
    case cursorScroll = 0x0D
    case navigate = 0x0E
    case streamStart = 0x10
    case videoFrame = 0x11
    case authHello = 0x20
    case authChallenge = 0x21
    case authProof = 0x22
    case authRejected = 0x23
    case sealed = 0x30
}

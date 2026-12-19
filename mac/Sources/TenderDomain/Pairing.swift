import Foundation

public struct DeviceID: Hashable, Sendable {
    public static let length = 16

    public let bytes: Data

    public init?(bytes: Data) {
        guard bytes.count == Self.length else {
            return nil
        }
        self.bytes = Data(bytes)
    }

    public init?(hex: String) {
        guard let bytes = HexText.bytes(from: hex) else {
            return nil
        }
        self.init(bytes: bytes)
    }

    public var hex: String { HexText.text(for: bytes) }
}

extension DeviceID: Codable {
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        guard let id = DeviceID(hex: try container.decode(String.self)) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not a device id")
        }
        self = id
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(hex)
    }
}

public struct PairingKey: Hashable, Sendable, Codable, CustomStringConvertible {
    public static let length = 32

    public let bytes: Data

    public init?(bytes: Data) {
        guard bytes.count == Self.length else {
            return nil
        }
        self.bytes = Data(bytes)
    }

    public var description: String { "PairingKey(redacted)" }
}

public struct PairedPhone: Equatable, Sendable, Codable {
    public static let unnamed = "Phone"

    public let id: DeviceID
    public var key: PairingKey
    public var name: String
    public var addresses: [ViewerEndpoint]
    public var lastConnected: Date?

    public init(id: DeviceID, key: PairingKey, name: String, addresses: [ViewerEndpoint] = [], lastConnected: Date? = nil) {
        self.id = id
        self.key = key
        self.name = name
        self.addresses = addresses
        self.lastConnected = lastConnected
    }
}

public struct PairingInvitation: Equatable, Sendable {
    public static let uriVersion = 2

    public let macID: DeviceID
    public let key: PairingKey
    public let macName: String

    public init(macID: DeviceID, key: PairingKey, macName: String) {
        self.macID = macID
        self.key = key
        self.macName = macName
    }

    public var uri: String {
        "tender://pair?v=\(Self.uriVersion)&mac=\(macID.hex)&key=\(Self.base64URL(key.bytes))&name=\(Self.percentEncoded(macName))"
    }

    private static let unreserved = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func percentEncoded(_ text: String) -> String {
        text.addingPercentEncoding(withAllowedCharacters: unreserved) ?? ""
    }
}

public struct LinkCredentials: Equatable, Sendable {
    public let macID: DeviceID
    public let knownKeys: [DeviceID: PairingKey]
    public let pendingKeys: [PairingKey]

    public init(macID: DeviceID, knownKeys: [DeviceID: PairingKey], pendingKeys: [PairingKey]) {
        self.macID = macID
        self.knownKeys = knownKeys
        self.pendingKeys = pendingKeys
    }

    public func keys(for phone: DeviceID) -> [PairingKey] {
        (knownKeys[phone].map { [$0] } ?? []) + pendingKeys.filter { $0 != knownKeys[phone] }
    }
}

enum HexText {
    static func text(for bytes: Data) -> String {
        bytes.map { String(format: "%02x", $0) }.joined()
    }

    static func bytes(from text: String) -> Data? {
        let digits = Array(text.utf8)
        guard digits.count.isMultiple(of: 2) else {
            return nil
        }
        var bytes = Data(capacity: digits.count / 2)
        for index in stride(from: 0, to: digits.count, by: 2) {
            guard let high = value(of: digits[index]), let low = value(of: digits[index + 1]) else {
                return nil
            }
            bytes.append(high << 4 | low)
        }
        return bytes
    }

    private static func value(of digit: UInt8) -> UInt8? {
        switch digit {
        case UInt8(ascii: "0")...UInt8(ascii: "9"): digit - UInt8(ascii: "0")
        case UInt8(ascii: "a")...UInt8(ascii: "f"): digit - UInt8(ascii: "a") + 10
        case UInt8(ascii: "A")...UInt8(ascii: "F"): digit - UInt8(ascii: "A") + 10
        default: nil
        }
    }
}

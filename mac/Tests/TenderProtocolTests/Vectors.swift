import Foundation

enum Vectors {
    static let directory = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .appendingPathComponent("../../../protocol-vectors")
        .standardizedFileURL

    static let handshake = try! JSONSerialization.jsonObject(
        with: Data(contentsOf: directory.appendingPathComponent("handshake.json"))
    ) as! [String: Any]

    static let pairingKey = field("pairingKey")
    static let macID = field("macId")
    static let deviceID = field("deviceId")
    static let macNonce = field("macNonce")
    static let phoneNonce = field("phoneNonce")
    static let transcript = field("transcript")
    static let phoneProof = field("phoneProof")
    static let macProof = field("macProof")
    static let macToPhoneKey = field("macToPhoneKey")
    static let phoneToMacKey = field("phoneToMacKey")
    static let sealed = handshake["sealed"] as! [[String: Any]]

    static func message(named name: String) throws -> Data {
        hex(try String(contentsOf: directory.appendingPathComponent("\(name).hex"), encoding: .utf8))
    }

    static func hex(_ text: String) -> Data {
        let digits = Array(text.filter(\.isHexDigit))
        return Data(stride(from: 0, to: digits.count, by: 2).map { UInt8(String(digits[$0...$0 + 1]), radix: 16)! })
    }

    private static func field(_ name: String) -> Data {
        hex(handshake[name] as! String)
    }
}

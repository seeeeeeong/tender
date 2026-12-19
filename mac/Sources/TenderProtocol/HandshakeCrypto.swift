import CryptoKit
import Foundation

public struct SessionKeys: Equatable, Sendable {
    public let macToPhone: Data
    public let phoneToMac: Data
}

public enum HandshakeCrypto {
    private static let phoneProofLabel = Data("tender v2 phone proof".utf8)
    private static let macProofLabel = Data("tender v2 mac proof".utf8)
    private static let sessionInfo = Data("tender v2 session".utf8)
    private static let sessionKeyLength = 32

    public static func transcript(macID: Data, deviceID: Data, macNonce: Data, phoneNonce: Data) -> Data {
        macID + deviceID + macNonce + phoneNonce
    }

    public static func phoneProof(key: Data, transcript: Data) -> Data {
        authenticationCode(key: key, message: phoneProofLabel + transcript)
    }

    public static func macProof(key: Data, transcript: Data) -> Data {
        authenticationCode(key: key, message: macProofLabel + transcript)
    }

    public static func sessionKeys(key: Data, macNonce: Data, phoneNonce: Data) -> SessionKeys {
        let derived = HKDF<SHA256>.deriveKey(
            inputKeyMaterial: SymmetricKey(data: key),
            salt: macNonce + phoneNonce,
            info: sessionInfo,
            outputByteCount: sessionKeyLength * 2
        )
        let bytes = derived.withUnsafeBytes { Data($0) }
        return SessionKeys(macToPhone: bytes.prefix(sessionKeyLength), phoneToMac: bytes.suffix(sessionKeyLength))
    }

    public static func constantTimeEquals(_ lhs: Data, _ rhs: Data) -> Bool {
        guard lhs.count == rhs.count else {
            return false
        }
        return zip(lhs, rhs).reduce(UInt8(0)) { $0 | ($1.0 ^ $1.1) } == 0
    }

    private static func authenticationCode(key: Data, message: Data) -> Data {
        Data(HMAC<SHA256>.authenticationCode(for: message, using: SymmetricKey(data: key)))
    }
}

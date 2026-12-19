import Foundation

public enum HandshakeError: Error, Equatable {
    case rejected(RejectionReason?)
    case unknownPhone(deviceID: Data)
    case badPhoneProof
    case phoneSpeaksVersion1
    case unexpectedMessage
}

public struct HandshakeOutcome: Sendable {
    public let deviceID: Data
    public let key: Data
    public let proof: TenderMessage
    public let sealer: MessageSealer
    public let opener: MessageOpener
}

public struct MacHandshake: Sendable {
    public let hello: TenderMessage
    private let macID: Data
    private let macNonce: Data

    public init(macID: Data, macNonce: Data) {
        precondition(macID.count == TenderMessage.identifierLength && macNonce.count == TenderMessage.nonceLength)
        self.macID = macID
        self.macNonce = macNonce
        hello = .authHello(protocolVersion: TenderMessage.protocolVersion, macID: macID, macNonce: macNonce)
    }

    public func answer(_ reply: TenderMessage, keys: (Data) -> [Data]) throws -> HandshakeOutcome {
        switch reply {
        case let .authChallenge(deviceID, phoneNonce, phoneProof):
            return try verify(deviceID: deviceID, phoneNonce: phoneNonce, phoneProof: phoneProof, keys: keys(deviceID))
        case let .authRejected(reason):
            throw HandshakeError.rejected(RejectionReason(rawValue: reason))
        case .hello:
            throw HandshakeError.phoneSpeaksVersion1
        default:
            throw HandshakeError.unexpectedMessage
        }
    }

    private func verify(deviceID: Data, phoneNonce: Data, phoneProof: Data, keys: [Data]) throws -> HandshakeOutcome {
        guard !keys.isEmpty else {
            throw HandshakeError.unknownPhone(deviceID: deviceID)
        }
        let transcript = HandshakeCrypto.transcript(macID: macID, deviceID: deviceID, macNonce: macNonce, phoneNonce: phoneNonce)
        let matches = keys.filter {
            HandshakeCrypto.constantTimeEquals(HandshakeCrypto.phoneProof(key: $0, transcript: transcript), phoneProof)
        }
        guard let key = matches.first else {
            throw HandshakeError.badPhoneProof
        }
        let sessionKeys = HandshakeCrypto.sessionKeys(key: key, macNonce: macNonce, phoneNonce: phoneNonce)
        return HandshakeOutcome(
            deviceID: deviceID,
            key: key,
            proof: .authProof(macProof: HandshakeCrypto.macProof(key: key, transcript: transcript)),
            sealer: MessageSealer(key: sessionKeys.macToPhone, direction: .macToPhone),
            opener: MessageOpener(key: sessionKeys.phoneToMac, direction: .phoneToMac)
        )
    }
}

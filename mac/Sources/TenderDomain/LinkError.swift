import Foundation

public enum LinkRejection: Equatable, Sendable {
    case unknownMac
    case badProof
    case unsupportedVersion
    case unspecified
}

public enum LinkError: Error, Equatable, Sendable {
    case invalidPort(UInt16)
    case unreachable(String)
    case rejected(LinkRejection)
    case unknownPhone
    case badPhoneProof
    case phoneAppOutdated
    case timedOut
    case protocolViolation(String)
    case notConnected

    public var reachedPhone: Bool {
        switch self {
        case .invalidPort, .unreachable, .timedOut, .notConnected:
            return false
        case .rejected, .unknownPhone, .badPhoneProof, .phoneAppOutdated, .protocolViolation:
            return true
        }
    }
}

extension LinkError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case let .invalidPort(port):
            return "Port \(port) is not valid"
        case let .unreachable(reason):
            return "Could not reach the phone: \(reason)"
        case .rejected(.unknownMac):
            return "The phone does not know this Mac. Pair it again from the Tender menu"
        case .rejected(.badProof):
            return "The phone could not verify this Mac. Pair it again from the Tender menu"
        case .rejected(.unsupportedVersion):
            return "The phone app speaks another protocol version; update Tender on both sides"
        case .rejected(.unspecified):
            return "The phone refused the connection"
        case .unknownPhone:
            return "This Mac does not know the phone. Pair it again from the Tender menu"
        case .badPhoneProof:
            return "The phone could not prove it is paired with this Mac"
        case .phoneAppOutdated:
            return "The phone app is too old for this Mac; update Tender on the phone"
        case .timedOut:
            return "The phone did not answer in time"
        case let .protocolViolation(reason):
            return "The phone sent something unexpected: \(reason)"
        case .notConnected:
            return "Not connected to the phone"
        }
    }
}

import Foundation
import Network
import TenderDomain
import TenderProtocol

enum HandshakeReceiver {
    private static let receiveChunk = 64 * 1024

    static func firstMessage(on connection: NWConnection, timeout: TimeInterval) async throws -> (TenderMessage, MessageDecoder) {
        try await withThrowingTaskGroup(of: (TenderMessage, MessageDecoder).self) { group in
            group.addTask {
                try await read(from: connection)
            }
            group.addTask {
                try await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                throw LinkError.timedOut
            }
            defer { group.cancelAll() }
            guard let first = try await group.next() else {
                throw LinkError.notConnected
            }
            return first
        }
    }

    private static func read(from connection: NWConnection) async throws -> (TenderMessage, MessageDecoder) {
        var decoder = MessageDecoder()
        while true {
            let (data, isComplete) = try await chunk(from: connection)
            let messages = try decoder.append(data)
            if let first = messages.first {
                guard messages.count == 1 else {
                    throw LinkError.protocolViolation("the phone sent messages before the handshake finished")
                }
                return (first, decoder)
            }
            if isComplete {
                throw LinkError.unreachable("the phone closed the connection during the handshake")
            }
        }
    }

    private static func chunk(from connection: NWConnection) async throws -> (Data, Bool) {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<(Data, Bool), Error>) in
                connection.receive(minimumIncompleteLength: 1, maximumLength: receiveChunk) { data, _, isComplete, error in
                    if let error {
                        continuation.resume(throwing: LinkError.unreachable(error.localizedDescription))
                    } else {
                        continuation.resume(returning: (data ?? Data(), isComplete))
                    }
                }
            }
        } onCancel: {
            connection.cancel()
        }
    }
}

enum LinkErrors {
    static func translate(_ error: Error) -> Error {
        switch error {
        case let error as HandshakeError:
            return translate(error)
        case let error as SealedChannelError:
            return LinkError.protocolViolation(describe(error))
        case is MessageDecoderError:
            return LinkError.protocolViolation("a malformed message")
        default:
            return error
        }
    }

    private static func translate(_ error: HandshakeError) -> LinkError {
        switch error {
        case let .rejected(reason):
            return .rejected(rejection(reason))
        case .unknownPhone:
            return .unknownPhone
        case .badPhoneProof:
            return .badPhoneProof
        case .phoneSpeaksVersion1:
            return .phoneAppOutdated
        case .unexpectedMessage:
            return .protocolViolation("an unexpected handshake message")
        }
    }

    private static func rejection(_ reason: RejectionReason?) -> LinkRejection {
        switch reason {
        case .unknownMac: .unknownMac
        case .badProof: .badProof
        case .unsupportedVersion: .unsupportedVersion
        case nil: .unspecified
        }
    }

    private static func describe(_ error: SealedChannelError) -> String {
        switch error {
        case let .unexpectedCounter(expected, received):
            return "message counter \(received) where \(expected) was expected"
        case .authenticationFailed:
            return "a message that failed authentication"
        case .notSealed:
            return "an unencrypted message"
        case .counterExhausted:
            return "too many messages"
        }
    }
}

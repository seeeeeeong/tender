import Foundation
import Network
import TenderDomain
import TenderProtocol

final class FakePhone: @unchecked Sendable {
    enum Behavior {
        case accept
        case reject(RejectionReason)
        case forgeProof
        case refuseMacProof
        case silent
    }

    static let deviceID = DeviceID(bytes: Data(repeating: 0xB0, count: 16))!
    static let phoneNonce = Data(repeating: 0x60, count: 32)

    private let key: PairingKey
    private let behavior: Behavior
    private let listener: NWListener
    private let queue = DispatchQueue(label: "tender.tests.phone")
    private let lock = NSLock()
    private var connections: [NWConnection] = []
    private var received: [TenderMessage] = []
    private var proofVerified = false

    init(key: PairingKey, behavior: Behavior) throws {
        self.key = key
        self.behavior = behavior
        listener = try NWListener(using: .tcp, on: .any)
    }

    var receivedMessages: [TenderMessage] { lock.withLock { received } }
    var acceptedProof: Bool { lock.withLock { proofVerified } }

    func start() async throws -> UInt16 {
        listener.newConnectionHandler = { [weak self] connection in
            self?.serve(connection)
        }
        return try await withCheckedThrowingContinuation { continuation in
            listener.stateUpdateHandler = { [listener] state in
                switch state {
                case .ready:
                    listener.stateUpdateHandler = nil
                    continuation.resume(returning: listener.port?.rawValue ?? 0)
                case let .failed(error):
                    listener.stateUpdateHandler = nil
                    continuation.resume(throwing: error)
                default:
                    break
                }
            }
            listener.start(queue: queue)
        }
    }

    func stop() {
        listener.cancel()
        lock.withLock { connections }.forEach { $0.cancel() }
    }

    private func serve(_ connection: NWConnection) {
        lock.withLock { connections.append(connection) }
        connection.start(queue: queue)
        Task {
            var reader = Reader(connection: connection)
            guard case let .authHello(_, macID, macNonce)? = try? await reader.next() else {
                return connection.cancel()
            }
            switch behavior {
            case let .reject(reason):
                send(.authRejected(reason: reason.rawValue), on: connection)
                return
            case .silent:
                return
            case .accept, .forgeProof, .refuseMacProof:
                break
            }
            let transcript = HandshakeCrypto.transcript(macID: macID, deviceID: Self.deviceID.bytes, macNonce: macNonce, phoneNonce: Self.phoneNonce)
            let proofKey = if case .forgeProof = behavior { Data(repeating: 0xEE, count: 32) } else { key.bytes }
            send(.authChallenge(
                deviceID: Self.deviceID.bytes,
                phoneNonce: Self.phoneNonce,
                phoneProof: HandshakeCrypto.phoneProof(key: proofKey, transcript: transcript)
            ), on: connection)
            let refusesProof = if case .refuseMacProof = behavior { true } else { false }
            guard case let .authProof(macProof)? = try? await reader.next(), !refusesProof,
                  HandshakeCrypto.constantTimeEquals(macProof, HandshakeCrypto.macProof(key: key.bytes, transcript: transcript)) else {
                send(.authRejected(reason: RejectionReason.badProof.rawValue), on: connection)
                return
            }
            lock.withLock { proofVerified = true }
            let keys = HandshakeCrypto.sessionKeys(key: key.bytes, macNonce: macNonce, phoneNonce: Self.phoneNonce)
            var sealer = MessageSealer(key: keys.phoneToMac, direction: .phoneToMac)
            var opener = MessageOpener(key: keys.macToPhone, direction: .macToPhone)
            let introduction: [TenderMessage] = [
                .hello(protocolVersion: 1, widthPixels: 2184, heightPixels: 1968, densityDpi: 374),
                .deviceName("Galaxy Z Fold8"),
                .addresses(port: 7420, entries: [Data([192, 168, 0, 10])]),
            ]
            for message in introduction {
                if let sealed = try? sealer.seal(message) {
                    send(sealed, on: connection)
                }
            }
            while let sealed = try? await reader.next(), let message = try? opener.open(sealed) {
                lock.withLock { received.append(message) }
            }
        }
    }

    private func send(_ message: TenderMessage, on connection: NWConnection) {
        connection.send(content: MessageEncoder.encode(message), completion: .idempotent)
    }

    private struct Reader {
        let connection: NWConnection
        var decoder = MessageDecoder()
        var pending: [TenderMessage] = []

        mutating func next() async throws -> TenderMessage? {
            while pending.isEmpty {
                let (data, isComplete) = try await chunk()
                pending += try decoder.append(data)
                if pending.isEmpty && isComplete {
                    return nil
                }
            }
            return pending.removeFirst()
        }

        private func chunk() async throws -> (Data, Bool) {
            try await withCheckedThrowingContinuation { continuation in
                connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { data, _, isComplete, error in
                    if let error {
                        continuation.resume(throwing: error)
                    } else {
                        continuation.resume(returning: (data ?? Data(), isComplete))
                    }
                }
            }
        }
    }
}

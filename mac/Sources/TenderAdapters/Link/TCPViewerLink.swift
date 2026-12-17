import Foundation
import Network
import TenderDomain
import TenderProtocol

public enum ViewerLinkError: Error, Equatable {
    case invalidPort(UInt16)
    case connectionFailed(String)
    case unsupportedProtocolVersion(UInt8)
    case notConnected
}

public final class TCPViewerLink: ViewerLinkPort, @unchecked Sendable {
    private static let receiveChunk = 64 * 1024

    private let host: NWEndpoint.Host
    private let port: NWEndpoint.Port
    private let queue = DispatchQueue(label: "tender.link")
    private var connection: NWConnection?

    public init(host: String, port: UInt16) throws {
        guard let port = NWEndpoint.Port(rawValue: port) else {
            throw ViewerLinkError.invalidPort(port)
        }
        self.host = NWEndpoint.Host(host)
        self.port = port
    }

    public func connect() async throws -> AsyncThrowingStream<ViewerScreen, Error> {
        let connection = NWConnection(host: host, port: port, using: Self.parameters())
        try await Self.waitUntilReady(connection, on: queue)
        self.connection = connection
        return AsyncThrowingStream { continuation in
            continuation.onTermination = { _ in connection.cancel() }
            receive(on: connection, decoder: MessageDecoder(), continuation: continuation)
        }
    }

    public func announceStream(_ geometry: DisplayGeometry) throws {
        try send(.streamStart(
            widthPixels: UInt32(geometry.widthPixels),
            heightPixels: UInt32(geometry.heightPixels)
        ))
    }

    public func accept(_ frame: EncodedFrame) throws {
        try send(.videoFrame(
            isKeyframe: frame.isKeyframe,
            presentationTimeMicros: UInt64(max(0, frame.presentationTime * 1_000_000)),
            data: frame.payload
        ))
    }

    public func close() throws {
        connection?.cancel()
        connection = nil
    }

    private func send(_ message: TenderMessage) throws {
        guard let connection else {
            throw ViewerLinkError.notConnected
        }
        connection.send(content: MessageEncoder.encode(message), completion: .idempotent)
    }

    private func receive(
        on connection: NWConnection,
        decoder: MessageDecoder,
        continuation: AsyncThrowingStream<ViewerScreen, Error>.Continuation
    ) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: Self.receiveChunk) { [weak self] data, _, isComplete, error in
            if let error {
                continuation.finish(throwing: error)
                return
            }
            var decoder = decoder
            do {
                for message in try decoder.append(data ?? Data()) {
                    if let screen = try Self.screen(from: message) {
                        continuation.yield(screen)
                    }
                }
            } catch {
                continuation.finish(throwing: error)
                return
            }
            guard !isComplete, let self else {
                continuation.finish()
                return
            }
            self.receive(on: connection, decoder: decoder, continuation: continuation)
        }
    }

    private static func screen(from message: TenderMessage) throws -> ViewerScreen? {
        switch message {
        case let .hello(version, width, height, density):
            guard version == TenderMessage.protocolVersion else {
                throw ViewerLinkError.unsupportedProtocolVersion(version)
            }
            return ViewerScreen(widthPixels: Int(width), heightPixels: Int(height), densityDpi: Int(density))
        case let .screenChanged(width, height, density):
            return ViewerScreen(widthPixels: Int(width), heightPixels: Int(height), densityDpi: Int(density))
        case .streamStart, .videoFrame:
            return nil
        }
    }

    private static func parameters() -> NWParameters {
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        return NWParameters(tls: nil, tcp: tcp)
    }

    private static func waitUntilReady(_ connection: NWConnection, on queue: DispatchQueue) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    connection.stateUpdateHandler = nil
                    continuation.resume()
                case let .failed(error), let .waiting(error):
                    connection.stateUpdateHandler = nil
                    connection.cancel()
                    continuation.resume(throwing: ViewerLinkError.connectionFailed(error.localizedDescription))
                default:
                    break
                }
            }
            connection.start(queue: queue)
        }
    }
}

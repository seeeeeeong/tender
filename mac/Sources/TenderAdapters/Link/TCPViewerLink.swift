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

extension ViewerLinkError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case let .invalidPort(port):
            return "Port \(port) is not valid"
        case let .connectionFailed(reason):
            return "Could not reach the phone: \(reason)"
        case let .unsupportedProtocolVersion(version):
            return "The phone app speaks protocol version \(version); update Tender on both sides"
        case .notConnected:
            return "Not connected to the phone"
        }
    }
}

public final class TCPViewerLink: ViewerLinkPort, @unchecked Sendable {
    private static let receiveChunk = 64 * 1024
    private static let maxFramesInFlight = 3
    private static let connectionTimeoutSeconds = 5

    private let host: NWEndpoint.Host
    private let port: NWEndpoint.Port
    private let queue = DispatchQueue(label: "tender.link")
    private let lock = NSLock()
    private var connection: NWConnection?
    private var events: AsyncThrowingStream<ViewerEvent, Error>.Continuation?
    private var gate = FrameGate(maxInFlight: maxFramesInFlight)

    public init(host: String, port: UInt16) throws {
        guard let port = NWEndpoint.Port(rawValue: port) else {
            throw ViewerLinkError.invalidPort(port)
        }
        self.host = NWEndpoint.Host(host)
        self.port = port
    }

    public func connect() async throws -> AsyncThrowingStream<ViewerEvent, Error> {
        let connection = NWConnection(host: host, port: port, using: Self.parameters())
        try await Self.waitUntilReady(connection, on: queue)
        return AsyncThrowingStream { continuation in
            continuation.onTermination = { _ in connection.cancel() }
            lock.withLock {
                self.connection = connection
                self.events = continuation
                self.gate = FrameGate(maxInFlight: Self.maxFramesInFlight)
            }
            receive(on: connection, decoder: MessageDecoder(), continuation: continuation)
        }
    }

    public func announceStream(_ geometry: DisplayGeometry) throws {
        let connection = try activeConnection()
        let message = TenderMessage.streamStart(
            widthPixels: UInt32(geometry.widthPixels),
            heightPixels: UInt32(geometry.heightPixels)
        )
        connection.send(content: MessageEncoder.encode(message), completion: .idempotent)
    }

    public func accept(_ frame: EncodedFrame) throws {
        let connection = try activeConnection()
        guard lock.withLock({ gate.admit(isKeyframe: frame.isKeyframe) }) == .send else {
            return
        }
        let message = TenderMessage.videoFrame(
            isKeyframe: frame.isKeyframe,
            presentationTimeMicros: UInt64(max(0, frame.presentationTime * 1_000_000)),
            data: frame.payload
        )
        connection.send(content: MessageEncoder.encode(message), completion: .contentProcessed { [weak self] _ in
            self?.frameSent()
        })
    }

    public func close() throws {
        lock.withLock {
            connection?.cancel()
            connection = nil
            events = nil
        }
    }

    private func activeConnection() throws -> NWConnection {
        guard let connection = lock.withLock({ connection }) else {
            throw ViewerLinkError.notConnected
        }
        return connection
    }

    private func frameSent() {
        let (completion, events) = lock.withLock { (gate.complete(), self.events) }
        guard completion.requestKeyframe else {
            return
        }
        events?.yield(.framesDropped(completion.droppedFrames))
        events?.yield(.keyframeRequested)
    }

    private func receive(
        on connection: NWConnection,
        decoder: MessageDecoder,
        continuation: AsyncThrowingStream<ViewerEvent, Error>.Continuation
    ) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: Self.receiveChunk) { [weak self] data, _, isComplete, error in
            if let error {
                continuation.finish(throwing: error)
                return
            }
            var decoder = decoder
            do {
                for message in try decoder.append(data ?? Data()) {
                    if let event = try Self.event(from: message) {
                        continuation.yield(event)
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

    private static func event(from message: TenderMessage) throws -> ViewerEvent? {
        switch message {
        case let .hello(version, width, height, density):
            guard version == TenderMessage.protocolVersion else {
                throw ViewerLinkError.unsupportedProtocolVersion(version)
            }
            return .screen(ViewerScreen(widthPixels: Int(width), heightPixels: Int(height), densityDpi: Int(density)))
        case let .screenChanged(width, height, density):
            return .screen(ViewerScreen(widthPixels: Int(width), heightPixels: Int(height), densityDpi: Int(density)))
        case let .frameRendered(presentationTimeMicros):
            return .frameRendered(presentationTime: TimeInterval(presentationTimeMicros) / 1_000_000)
        case .keyframeRequest:
            return .keyframeRequested
        case .pointer, .scroll, .textInput, .keyInput:
            return ViewerInputTranslator.input(from: message).map(ViewerEvent.input)
        case .streamStart, .videoFrame:
            return nil
        }
    }

    private static func parameters() -> NWParameters {
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        tcp.connectionTimeout = connectionTimeoutSeconds
        return NWParameters(tls: nil, tcp: tcp)
    }

    private static func waitUntilReady(_ connection: NWConnection, on queue: DispatchQueue) async throws {
        try Task.checkCancellation()
        try await withTaskCancellationHandler {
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
                    case .cancelled:
                        connection.stateUpdateHandler = nil
                        continuation.resume(throwing: CancellationError())
                    default:
                        break
                    }
                }
                connection.start(queue: queue)
            }
        } onCancel: {
            connection.cancel()
        }
    }
}

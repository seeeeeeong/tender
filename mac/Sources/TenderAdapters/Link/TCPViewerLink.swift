import Foundation
import Network
import TenderDomain
import TenderProtocol

public final class TCPViewerLink: ViewerLinkPort, @unchecked Sendable {
    private static let receiveChunk = 64 * 1024
    private static let maxFramesInFlight = 3
    private static let connectionTimeoutSeconds = 5
    public static let standardHandshakeTimeout: TimeInterval = 5

    private let endpoint: NWEndpoint
    private let credentials: LinkCredentials
    private let random: RandomPort
    private let handshakeTimeout: TimeInterval
    private let queue = DispatchQueue(label: "tender.link")
    private let lock = NSLock()
    private var connection: NWConnection?
    private var verified: VerifiedHandshake?
    private var sealer: MessageSealer?
    private var events: AsyncThrowingStream<ViewerEvent, Error>.Continuation?
    private var gate = FrameGate(maxInFlight: maxFramesInFlight)

    public init(
        route: PhoneRoute,
        credentials: LinkCredentials,
        random: RandomPort,
        handshakeTimeout: TimeInterval = TCPViewerLink.standardHandshakeTimeout
    ) throws {
        endpoint = try Self.endpoint(for: route)
        self.credentials = credentials
        self.random = random
        self.handshakeTimeout = handshakeTimeout
    }

    public func authenticate() async throws -> AuthenticatedPhone {
        let connection = NWConnection(to: endpoint, using: Self.parameters())
        lock.withLock { self.connection = connection }
        try await Self.waitUntilReady(connection, on: queue)
        do {
            let handshake = MacHandshake(macID: credentials.macID.bytes, macNonce: random.bytes(count: TenderMessage.nonceLength))
            connection.send(content: MessageEncoder.encode(handshake.hello), completion: .idempotent)
            let (reply, decoder) = try await HandshakeReceiver.firstMessage(on: connection, timeout: handshakeTimeout)
            let outcome = try handshake.answer(reply) { [credentials] deviceID in
                DeviceID(bytes: deviceID).map { credentials.keys(for: $0).map(\.bytes) } ?? []
            }
            guard let phone = DeviceID(bytes: outcome.deviceID), let key = PairingKey(bytes: outcome.key) else {
                throw LinkError.protocolViolation("a malformed handshake")
            }
            try lock.withLock {
                guard self.connection === connection else {
                    throw CancellationError()
                }
                verified = VerifiedHandshake(outcome: outcome, decoder: decoder)
            }
            return AuthenticatedPhone(phone: phone, key: key)
        } catch {
            connection.cancel()
            throw LinkErrors.translate(error)
        }
    }

    public func open() throws -> AsyncThrowingStream<ViewerEvent, Error> {
        let (connection, verified) = try takeVerifiedHandshake()
        connection.send(content: MessageEncoder.encode(verified.outcome.proof), completion: .idempotent)
        return AsyncThrowingStream { continuation in
            continuation.onTermination = { _ in connection.cancel() }
            lock.withLock {
                self.sealer = verified.outcome.sealer
                self.events = continuation
                self.gate = FrameGate(maxInFlight: Self.maxFramesInFlight)
            }
            receive(on: connection, decoder: verified.decoder, opener: verified.outcome.opener, continuation: continuation)
        }
    }

    public func announceStream(_ stream: PixelSize) throws {
        let message = TenderMessage.streamStart(
            widthPixels: UInt32(stream.width),
            heightPixels: UInt32(stream.height)
        )
        try send(message, completion: .idempotent)
    }

    public func accept(_ frame: EncodedFrame) throws {
        guard lock.withLock({ sealer != nil }) else {
            throw LinkError.notConnected
        }
        guard lock.withLock({ gate.admit(isKeyframe: frame.isKeyframe) }) == .send else {
            return
        }
        let message = TenderMessage.videoFrame(
            isKeyframe: frame.isKeyframe,
            presentationTimeMicros: UInt64(max(0, frame.presentationTime * 1_000_000)),
            data: frame.payload
        )
        try send(message, completion: .contentProcessed { [weak self] _ in
            self?.frameSent()
        })
    }

    public func close() throws {
        lock.withLock {
            connection?.cancel()
            connection = nil
            verified = nil
            sealer = nil
            events = nil
        }
    }

    private func takeVerifiedHandshake() throws -> (NWConnection, VerifiedHandshake) {
        lock.lock()
        defer { lock.unlock() }
        guard let connection, let verified else {
            throw LinkError.notConnected
        }
        self.verified = nil
        return (connection, verified)
    }

    private func send(_ message: TenderMessage, completion: NWConnection.SendCompletion) throws {
        try lock.withLock {
            guard let connection, var sealer = self.sealer else {
                throw LinkError.notConnected
            }
            let sealed = try sealer.seal(message)
            self.sealer = sealer
            connection.send(content: MessageEncoder.encode(sealed), completion: completion)
        }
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
        opener: MessageOpener,
        continuation: AsyncThrowingStream<ViewerEvent, Error>.Continuation
    ) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: Self.receiveChunk) { [weak self] data, _, isComplete, error in
            if let error {
                continuation.finish(throwing: error)
                return
            }
            var decoder = decoder
            var opener = opener
            do {
                for outer in try decoder.append(data ?? Data()) {
                    if case let .authRejected(reason) = outer {
                        throw HandshakeError.rejected(RejectionReason(rawValue: reason))
                    }
                    if let message = try opener.open(outer), let event = Self.event(from: message) {
                        continuation.yield(event)
                    }
                }
            } catch {
                continuation.finish(throwing: LinkErrors.translate(error))
                return
            }
            guard !isComplete, let self else {
                continuation.finish()
                return
            }
            self.receive(on: connection, decoder: decoder, opener: opener, continuation: continuation)
        }
    }

    private static func event(from message: TenderMessage) -> ViewerEvent? {
        switch message {
        case let .hello(_, width, height, density), let .screenChanged(width, height, density):
            return .screen(ViewerScreen(widthPixels: Int(width), heightPixels: Int(height), densityDpi: Int(density)))
        case let .frameRendered(presentationTimeMicros):
            return .frameRendered(presentationTime: TimeInterval(presentationTimeMicros) / 1_000_000)
        case .keyframeRequest:
            return .keyframeRequested
        case .pointer, .scroll, .textInput, .keyInput:
            return ViewerInputTranslator.input(from: message).map(ViewerEvent.input)
        case .pointerDelta, .cursorButton, .cursorScroll:
            return ViewerInputTranslator.trackpad(from: message).map(ViewerEvent.trackpad)
        case .navigate:
            return ViewerInputTranslator.navigation(from: message).map(ViewerEvent.navigate)
        case let .deviceName(name):
            return .phoneName(name)
        case let .addresses(port, entries):
            return .addresses(entries.compactMap(AddressText.host(from:)).map { ViewerEndpoint(host: $0, port: port) })
        default:
            return nil
        }
    }

    private static func endpoint(for route: PhoneRoute) throws -> NWEndpoint {
        switch route {
        case let .address(endpoint):
            guard let port = NWEndpoint.Port(rawValue: endpoint.port), endpoint.port > 0 else {
                throw LinkError.invalidPort(endpoint.port)
            }
            return .hostPort(host: NWEndpoint.Host(endpoint.host), port: port)
        case let .service(name, domain):
            return .service(name: name, type: BonjourPhoneBrowser.serviceType, domain: domain, interface: nil)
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
                let readiness = Readiness(continuation: continuation, connection: connection)
                connection.stateUpdateHandler = { state in
                    switch state {
                    case .ready:
                        readiness.succeed()
                    case let .failed(error), let .waiting(error):
                        readiness.fail(LinkError.unreachable(error.localizedDescription))
                    case .cancelled:
                        readiness.fail(CancellationError())
                    default:
                        break
                    }
                }
                queue.asyncAfter(deadline: .now() + .seconds(connectionTimeoutSeconds)) {
                    readiness.fail(LinkError.unreachable("no answer within \(connectionTimeoutSeconds) seconds"))
                }
                connection.start(queue: queue)
            }
        } onCancel: {
            connection.cancel()
        }
    }
}

private final class Readiness: @unchecked Sendable {
    private let continuation: CheckedContinuation<Void, Error>
    private let connection: NWConnection
    private var settled = false

    init(continuation: CheckedContinuation<Void, Error>, connection: NWConnection) {
        self.continuation = continuation
        self.connection = connection
    }

    func succeed() {
        guard settle() else {
            return
        }
        continuation.resume()
    }

    func fail(_ error: Error) {
        guard settle() else {
            return
        }
        connection.cancel()
        continuation.resume(throwing: error)
    }

    private func settle() -> Bool {
        guard !settled else {
            return false
        }
        settled = true
        connection.stateUpdateHandler = nil
        return true
    }
}

private struct VerifiedHandshake {
    let outcome: HandshakeOutcome
    let decoder: MessageDecoder
}

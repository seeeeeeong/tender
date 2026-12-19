import Foundation
import TenderDomain

final class TracingViewerLink: ViewerLinkPort, @unchecked Sendable {
    private let inner: ViewerLinkPort
    private let startedAt = Date()

    init(wrapping inner: ViewerLinkPort) {
        self.inner = inner
    }

    func authenticate() async throws -> AuthenticatedPhone {
        let phone = try await inner.authenticate()
        Self.trace("authenticated phone \(phone.phone.hex)", since: startedAt)
        return phone
    }

    func open() throws -> AsyncThrowingStream<ViewerEvent, Error> {
        let events = try inner.open()
        let startedAt = startedAt
        return AsyncThrowingStream { continuation in
            let forwarding = Task {
                do {
                    for try await event in events {
                        Self.trace("event \(event)", since: startedAt)
                        continuation.yield(event)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in forwarding.cancel() }
        }
    }

    func announceStream(_ geometry: DisplayGeometry) throws {
        Self.trace("stream \(geometry.widthPixels)x\(geometry.heightPixels)", since: startedAt)
        try inner.announceStream(geometry)
    }

    func accept(_ frame: EncodedFrame) throws {
        Self.trace(
            "\(frame.isKeyframe ? "keyframe" : "frame") pts=\(String(format: "%.3f", frame.presentationTime)) \(frame.payload.count) bytes",
            since: startedAt
        )
        try inner.accept(frame)
    }

    func close() throws {
        try inner.close()
    }

    private static func trace(_ message: String, since start: Date) {
        print(String(format: "[%6.2f] ", Date().timeIntervalSince(start)) + message)
        fflush(stdout)
    }
}

import Foundation
import TenderDomain

final class TracingViewerLink: ViewerLinkPort, @unchecked Sendable {
    private let inner: ViewerLinkPort
    private let startedAt = Date()

    init(wrapping inner: ViewerLinkPort) {
        self.inner = inner
    }

    func connect() async throws -> AsyncThrowingStream<ViewerEvent, Error> {
        let events = try await inner.connect()
        let startedAt = startedAt
        return AsyncThrowingStream {
            var iterator = events.makeAsyncIterator()
            while let event = try await iterator.next() {
                Self.trace("event \(event)", since: startedAt)
                return event
            }
            return nil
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

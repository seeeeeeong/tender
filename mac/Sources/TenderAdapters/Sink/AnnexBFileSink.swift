import Foundation
import TenderDomain

public final class AnnexBFileSink: FrameSinkPort, @unchecked Sendable {
    public struct Summary: Equatable, Sendable {
        public let frames: Int
        public let keyframes: Int
        public let bytes: Int
    }

    private let handle: FileHandle
    private let lock = NSLock()
    private var frames = 0
    private var keyframes = 0
    private var bytes = 0

    public init(url: URL) throws {
        FileManager.default.createFile(atPath: url.path, contents: nil)
        handle = try FileHandle(forWritingTo: url)
    }

    public var summary: Summary {
        lock.withLock { Summary(frames: frames, keyframes: keyframes, bytes: bytes) }
    }

    public func accept(_ frame: EncodedFrame) throws {
        try lock.withLock {
            try handle.write(contentsOf: frame.payload)
            frames += 1
            keyframes += frame.isKeyframe ? 1 : 0
            bytes += frame.payload.count
        }
    }

    public func close() throws {
        try lock.withLock {
            try handle.close()
        }
    }
}

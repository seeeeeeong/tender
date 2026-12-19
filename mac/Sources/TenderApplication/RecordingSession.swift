import Foundation
import TenderDomain

public final class RecordingSession {
    private let display: VirtualDisplayPort
    private let source: FrameSourcePort
    private let sink: FrameSinkPort
    private let sinkFailure = FirstErrorRecorder()

    public init(display: VirtualDisplayPort, source: FrameSourcePort, sink: FrameSinkPort) {
        self.display = display
        self.source = source
        self.sink = sink
    }

    public func start(named name: String, geometry: DisplayGeometry) async throws -> DisplayID {
        let displayID = try await display.create(named: name, geometry: geometry)
        let sink = self.sink
        let sinkFailure = self.sinkFailure
        do {
            try await source.start(display: displayID, size: geometry.pixelSize) { frame in
                do {
                    try sink.accept(frame)
                } catch {
                    sinkFailure.record(error)
                }
            }
        } catch {
            display.destroy()
            throw error
        }
        return displayID
    }

    public func stop() async throws {
        await source.stop()
        display.destroy()
        try sink.close()
        if let error = sinkFailure.first {
            throw error
        }
    }
}

final class FirstErrorRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: Error?

    var first: Error? {
        lock.withLock { recorded }
    }

    func record(_ error: Error) {
        lock.withLock {
            if recorded == nil {
                recorded = error
            }
        }
    }
}

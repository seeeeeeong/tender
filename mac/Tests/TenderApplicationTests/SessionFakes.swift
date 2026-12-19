import Foundation
import TenderDomain

final class SpyVirtualDisplay: VirtualDisplayPort {
    var created: [DisplayGeometry] = []
    var reconfigured: [DisplayGeometry] = []
    var destroyed = false
    var onDestroy: () -> Void = {}

    func create(named name: String, geometry: DisplayGeometry) async throws -> DisplayID {
        created.append(geometry)
        return TestDisplays.viewerID
    }

    func reconfigure(to geometry: DisplayGeometry) async throws {
        reconfigured.append(geometry)
    }

    func globalFrame() -> ScreenRect? {
        created.isEmpty ? nil : TestDisplays.viewer.frame
    }

    func destroy() {
        onDestroy()
        destroyed = true
    }
}

final class SpyFrameSource: FrameSourcePort {
    private let emitOnStart: EncodedFrame?
    var started: [DisplayGeometry] = []
    var keyframeRequests = 0

    init(emitOnStart: EncodedFrame? = nil) {
        self.emitOnStart = emitOnStart
    }

    func start(
        display: DisplayID,
        geometry: DisplayGeometry,
        deliver: @escaping @Sendable (EncodedFrame) -> Void
    ) async throws {
        started.append(geometry)
        if let emitOnStart {
            deliver(emitOnStart)
        }
    }

    func requestKeyframe() {
        keyframeRequests += 1
    }

    func stop() async {}
}

final class ManualClock: ClockPort, @unchecked Sendable {
    private var current: TimeInterval

    init(now: TimeInterval) {
        current = now
    }

    func now() -> TimeInterval {
        current
    }

    func advance(by interval: TimeInterval) {
        current += interval
    }
}

@MainActor
final class RecordingSessionObserver: SessionObserverPort {
    var streams: [DisplayGeometry] = []
    var summaries: [LatencySummary] = []
    var names: [String] = []
    var addresses: [[ViewerEndpoint]] = []

    func streamStarted(_ geometry: DisplayGeometry) {
        streams.append(geometry)
    }

    func latencyMeasured(_ summary: LatencySummary) {
        summaries.append(summary)
    }

    func phoneNamed(_ name: String) {
        names.append(name)
    }

    func addressesReported(_ addresses: [ViewerEndpoint]) {
        self.addresses.append(addresses)
    }
}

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
        guard let geometry = reconfigured.last ?? created.last else {
            return nil
        }
        return ScreenRect(
            x: TestDisplays.viewer.frame.x,
            y: TestDisplays.viewer.frame.y,
            width: Double(geometry.widthPoints),
            height: Double(geometry.heightPoints)
        )
    }

    func destroy() {
        onDestroy()
        destroyed = true
    }
}

final class FakeMainDisplay: MainDisplayPort {
    static let builtIn = MainDisplay(
        id: TestDisplays.mainID,
        frame: TestDisplays.main.frame,
        pixelSize: PixelSize(width: 3024, height: 1964)
    )

    var display: MainDisplay?

    init(_ display: MainDisplay? = FakeMainDisplay.builtIn) {
        self.display = display
    }

    func mainDisplay() -> MainDisplay? {
        display
    }
}

final class SpyFrameSource: FrameSourcePort {
    private let emitOnStart: EncodedFrame?
    var started: [PixelSize] = []
    var startedDisplays: [DisplayID] = []
    var stops = 0
    var keyframeRequests = 0

    init(emitOnStart: EncodedFrame? = nil) {
        self.emitOnStart = emitOnStart
    }

    func start(
        display: DisplayID,
        size: PixelSize,
        deliver: @escaping @Sendable (EncodedFrame) -> Void
    ) async throws {
        started.append(size)
        startedDisplays.append(display)
        if let emitOnStart {
            deliver(emitOnStart)
        }
    }

    func requestKeyframe() {
        keyframeRequests += 1
    }

    func stop() async {
        stops += 1
    }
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
    var streams: [PixelSize] = []
    var summaries: [LatencySummary] = []
    var names: [String] = []
    var addresses: [[ViewerEndpoint]] = []

    func streamStarted(_ stream: PixelSize) {
        streams.append(stream)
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

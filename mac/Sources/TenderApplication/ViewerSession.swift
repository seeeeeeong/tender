import Foundation
import TenderDomain

public final class ViewerSession {
    public static let latencyReportInterval: TimeInterval = 5

    private let display: VirtualDisplayPort
    private let source: FrameSourcePort
    private let link: ViewerLinkPort
    private let clock: ClockPort
    private let observer: SessionObserverPort
    private let input: InputDispatcher
    private let windows: WindowShuttle
    private var displayID: DisplayID?
    private var geometry: DisplayGeometry?
    private var latencyWindow = LatencyWindow()
    private var latencyWindowStart: TimeInterval = 0
    private let repeatedFrames = RepeatedFrameLedger()

    public init(
        display: VirtualDisplayPort,
        source: FrameSourcePort,
        link: ViewerLinkPort,
        clock: ClockPort,
        observer: SessionObserverPort,
        injector: InputInjectorPort,
        windows: WindowShuttle
    ) {
        self.display = display
        self.source = source
        self.link = link
        self.clock = clock
        self.observer = observer
        input = InputDispatcher(injector: injector, clock: clock)
        self.windows = windows
    }

    public func run(_ events: AsyncThrowingStream<ViewerEvent, Error>, displayName: String) async throws {
        latencyWindowStart = clock.now()
        do {
            for try await event in events {
                try await handle(event, displayName: displayName)
            }
        } catch {
            await tearDown()
            throw error
        }
        await tearDown()
    }

    private func handle(_ event: ViewerEvent, displayName: String) async throws {
        switch event {
        case let .screen(screen):
            try await show(GeometryPolicy.geometry(for: screen), displayName: displayName)
        case .keyframeRequested:
            source.requestKeyframe()
        case let .frameRendered(presentationTime):
            if !repeatedFrames.consume(presentationTime) {
                latencyWindow.record(latency: clock.now() - presentationTime)
            }
            await reportLatencyIfDue()
        case let .framesDropped(count):
            latencyWindow.recordDropped(count)
            await reportLatencyIfDue()
        case let .input(viewerInput):
            guard let geometry, let frame = display.globalFrame() else {
                return
            }
            input.dispatch(viewerInput, through: StreamMapping(displayFrame: frame, streamWidthPixels: geometry.widthPixels))
        case let .phoneName(name):
            await observer.phoneNamed(name)
        case let .addresses(addresses):
            await observer.addressesReported(addresses)
        }
    }

    private func show(_ next: DisplayGeometry, displayName: String) async throws {
        guard next != geometry else {
            return
        }
        let id: DisplayID
        if let displayID {
            await source.stop()
            try await display.reconfigure(to: next)
            id = displayID
        } else {
            id = try await display.create(named: displayName, geometry: next)
            displayID = id
            await windows.attach(id)
        }
        geometry = next
        try link.announceStream(next)
        let link = self.link
        let repeatedFrames = self.repeatedFrames
        try await source.start(display: id, geometry: next) { frame in
            if frame.repeatsPreviousImage {
                repeatedFrames.remember(frame.presentationTime)
            }
            try? link.accept(frame)
        }
        await observer.streamStarted(next)
    }

    private func reportLatencyIfDue() async {
        let now = clock.now()
        guard now - latencyWindowStart >= Self.latencyReportInterval, !latencyWindow.isEmpty else {
            return
        }
        let summary = latencyWindow.close()
        await observer.latencyMeasured(summary)
        latencyWindowStart = now
    }

    private func tearDown() async {
        await source.stop()
        if displayID != nil {
            await windows.releaseDisplay()
        }
        display.destroy()
        try? link.close()
        displayID = nil
        geometry = nil
    }
}

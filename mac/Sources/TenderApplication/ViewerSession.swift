import Foundation
import TenderDomain

public enum ViewerSessionError: Error, Equatable {
    case mainDisplayUnavailable
}

extension ViewerSessionError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .mainDisplayUnavailable:
            return "The Mac's main display could not be found for mirroring"
        }
    }
}

public final class ViewerSession {
    public static let latencyReportInterval: TimeInterval = 5

    private let display: VirtualDisplayPort
    private let mainDisplay: MainDisplayPort
    private let source: FrameSourcePort
    private let link: ViewerLinkPort
    private let clock: ClockPort
    private let observer: SessionObserverPort
    private let input: InputDispatcher
    private let trackpad: TrackpadDispatcher
    private let injector: InputInjectorPort
    private let windows: WindowShuttle
    private let preferenceChanges: AsyncStream<StreamPreferences>
    private let preferenceSink: AsyncStream<StreamPreferences>.Continuation
    private var preferences: StreamPreferences
    private var screen: ViewerScreen?
    private var layout: StreamLayout?
    private var displayID: DisplayID?
    private var latencyWindow = LatencyWindow()
    private var latencyWindowStart: TimeInterval = 0
    private let repeatedFrames = RepeatedFrameLedger()

    public init(
        display: VirtualDisplayPort,
        mainDisplay: MainDisplayPort,
        source: FrameSourcePort,
        link: ViewerLinkPort,
        clock: ClockPort,
        observer: SessionObserverPort,
        injector: InputInjectorPort,
        cursor: CursorPort,
        windows: WindowShuttle,
        preferences: StreamPreferences = .standard
    ) {
        self.display = display
        self.mainDisplay = mainDisplay
        self.source = source
        self.link = link
        self.clock = clock
        self.observer = observer
        input = InputDispatcher(injector: injector, clock: clock)
        trackpad = TrackpadDispatcher(injector: injector, cursor: cursor, clock: clock)
        self.injector = injector
        self.windows = windows
        self.preferences = preferences
        (preferenceChanges, preferenceSink) = AsyncStream.makeStream(of: StreamPreferences.self)
    }

    public func apply(_ preferences: StreamPreferences) {
        preferenceSink.yield(preferences)
    }

    public func run(_ events: AsyncThrowingStream<ViewerEvent, Error>, displayName: String) async throws {
        latencyWindowStart = clock.now()
        let signals = SessionSignals(events: events, preferences: preferenceChanges)
        do {
            for try await signal in signals.stream {
                switch signal {
                case let .viewer(event):
                    try await handle(event, displayName: displayName)
                    signals.viewerEventHandled()
                case let .preferences(next):
                    try await change(to: next, displayName: displayName)
                }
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
            self.screen = screen
            try await refreshStream(displayName: displayName)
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
            guard let layout, let frame = inputFrame(for: layout) else {
                return
            }
            input.dispatch(viewerInput, through: StreamMapping(displayFrame: frame, streamWidthPixels: layout.stream.width))
        case let .trackpad(trackpadInput):
            trackpad.dispatch(trackpadInput)
        case let .navigate(direction):
            injector.inject(.key(direction.chord.key, direction.chord.modifiers))
        case let .phoneName(name):
            await observer.phoneNamed(name)
        case let .addresses(addresses):
            await observer.addressesReported(addresses)
        }
    }

    private func change(to next: StreamPreferences, displayName: String) async throws {
        guard next != preferences else {
            return
        }
        preferences = next
        try await refreshStream(displayName: displayName)
    }

    private func refreshStream(displayName: String) async throws {
        guard let screen else {
            return
        }
        let next = try layout(for: screen)
        guard next != layout else {
            return
        }
        if layout != nil {
            await source.stop()
        }
        let captured = try await prepareDisplay(for: next, displayName: displayName)
        layout = next
        try link.announceStream(next.stream)
        let link = self.link
        let repeatedFrames = self.repeatedFrames
        try await source.start(display: captured, size: next.stream) { frame in
            if frame.repeatsPreviousImage {
                repeatedFrames.remember(frame.presentationTime)
            }
            try? link.accept(frame)
        }
        await observer.streamStarted(next.stream)
    }

    private func layout(for screen: ViewerScreen) throws -> StreamLayout {
        switch preferences.mode {
        case .extend:
            return .extending(onto: screen, textSize: preferences.textSize)
        case .mirror:
            guard let main = mainDisplay.mainDisplay() else {
                throw ViewerSessionError.mainDisplayUnavailable
            }
            return .mirroring(main, onto: screen)
        }
    }

    private func prepareDisplay(for layout: StreamLayout, displayName: String) async throws -> DisplayID {
        switch layout {
        case let .extend(geometry, _):
            if let displayID {
                try await display.reconfigure(to: geometry)
                return displayID
            }
            let id = try await display.create(named: displayName, geometry: geometry)
            displayID = id
            await windows.attach(id)
            return id
        case let .mirror(main, _):
            await removeVirtualDisplay()
            return main.id
        }
    }

    private func inputFrame(for layout: StreamLayout) -> ScreenRect? {
        switch layout {
        case .extend:
            return display.globalFrame()
        case let .mirror(main, _):
            return main.frame
        }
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

    private func removeVirtualDisplay() async {
        guard displayID != nil else {
            return
        }
        await windows.releaseDisplay()
        display.destroy()
        displayID = nil
    }

    private func tearDown() async {
        await source.stop()
        await removeVirtualDisplay()
        preferenceSink.finish()
        try? link.close()
        layout = nil
        screen = nil
    }
}

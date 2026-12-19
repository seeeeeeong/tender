import Foundation
import TenderDomain
import XCTest
@testable import TenderApplication

@MainActor
final class ViewerSessionTests: XCTestCase {
    private let unfolded = ViewerScreen(widthPixels: 2448, heightPixels: 1848, densityDpi: 420)
    private let cover = ViewerScreen(widthPixels: 1248, heightPixels: 1972, densityDpi: 420)

    func testFirstScreenCreatesDisplayAndStartsStream() async throws {
        let display = SpyVirtualDisplay()
        let source = SpyFrameSource()
        let link = ScriptedViewerLink(events: [.screen(unfolded)])

        try await makeSession(display: display, source: source, link: link).run(displayName: "Tender")

        let expected = DisplayGeometry(widthPoints: 1224, heightPoints: 924, scale: 2)
        XCTAssertEqual(display.created, [expected])
        XCTAssertEqual(link.announced, [expected])
        XCTAssertEqual(source.started, [expected])
    }

    func testScreenChangeReconfiguresExistingDisplay() async throws {
        let display = SpyVirtualDisplay()
        let source = SpyFrameSource()
        let link = ScriptedViewerLink(events: [.screen(unfolded), .screen(cover)])

        try await makeSession(display: display, source: source, link: link).run(displayName: "Tender")

        let coverGeometry = DisplayGeometry(widthPoints: 624, heightPoints: 986, scale: 2)
        XCTAssertEqual(display.created.count, 1)
        XCTAssertEqual(display.reconfigured, [coverGeometry])
        XCTAssertEqual(link.announced.last, coverGeometry)
        XCTAssertEqual(source.started.count, 2)
    }

    func testRepeatedScreenDoesNotRestartStream() async throws {
        let source = SpyFrameSource()
        let link = ScriptedViewerLink(events: [.screen(unfolded), .screen(unfolded)])

        try await makeSession(source: source, link: link).run(displayName: "Tender")

        XCTAssertEqual(source.started.count, 1)
    }

    func testEncodedFramesGoToLink() async throws {
        let frame = EncodedFrame(payload: Data([1, 2]), isKeyframe: true, presentationTime: 0)
        let link = ScriptedViewerLink(events: [.screen(unfolded)])

        try await makeSession(source: SpyFrameSource(emitOnStart: frame), link: link).run(displayName: "Tender")

        XCTAssertEqual(link.frames, [frame])
    }

    func testKeyframeRequestReachesSource() async throws {
        let source = SpyFrameSource()
        let link = ScriptedViewerLink(events: [.screen(unfolded), .keyframeRequested])

        try await makeSession(source: source, link: link).run(displayName: "Tender")

        XCTAssertEqual(source.keyframeRequests, 1)
    }

    func testReportsLatencyOncePerInterval() async throws {
        let clock = ManualClock(now: 100)
        let observer = RecordingLatencyObserver()
        let link = ScriptedViewerLink(events: [
            .screen(unfolded),
            .frameRendered(presentationTime: 100 - 0.040),
            .framesDropped(3),
            .frameRendered(presentationTime: 100 - 0.020),
        ])
        link.onEvent = { event in
            if case .framesDropped = event {
                clock.advance(by: ViewerSession.latencyReportInterval)
            }
        }

        try await makeSession(link: link, clock: clock, observer: observer).run(displayName: "Tender")

        XCTAssertEqual(observer.summaries.count, 1)
        let summary = try XCTUnwrap(observer.summaries.first)
        XCTAssertEqual(summary.droppedFrames, 3)
        XCTAssertEqual(summary.renderedFrames, 1)
        XCTAssertEqual(summary.maximum, 0.040, accuracy: 0.0001)
    }

    func testRepeatedImagesAreLeftOutOfLatency() async throws {
        let clock = ManualClock(now: 100)
        let observer = RecordingLatencyObserver()
        let repeated = EncodedFrame(payload: Data([9]), isKeyframe: false, presentationTime: 90, repeatsPreviousImage: true)
        let link = ScriptedViewerLink(events: [
            .screen(unfolded),
            .frameRendered(presentationTime: 90),
            .frameRendered(presentationTime: 100 - 0.030),
            .framesDropped(0),
        ])
        link.onEvent = { event in
            if case .framesDropped = event {
                clock.advance(by: ViewerSession.latencyReportInterval)
            }
        }

        try await makeSession(source: SpyFrameSource(emitOnStart: repeated), link: link, clock: clock, observer: observer)
            .run(displayName: "Tender")

        let summary = try XCTUnwrap(observer.summaries.first)
        XCTAssertEqual(summary.renderedFrames, 1)
        XCTAssertEqual(summary.maximum, 0.030, accuracy: 0.0001)
    }

    func testDisconnectTearsEverythingDown() async throws {
        let display = SpyVirtualDisplay()
        let link = ScriptedViewerLink(events: [.screen(unfolded)], failure: TestError.dropped)

        do {
            try await makeSession(display: display, link: link).run(displayName: "Tender")
            XCTFail("expected run to throw")
        } catch {
            XCTAssertEqual(error as? TestError, .dropped)
        }
        XCTAssertTrue(display.destroyed)
        XCTAssertTrue(link.closed)
    }

    func testInputReachesInjectorAtGlobalPoint() async throws {
        let injector = RecordingInjector()
        let link = ScriptedViewerLink(events: [
            .screen(unfolded),
            .input(.pointer(.move, NormalizedPoint(x: 0.5, y: 0.5))),
            .input(.scroll(NormalizedPoint(x: 0, y: 0), deltaX: 0, deltaY: 40)),
        ])

        try await makeSession(link: link, injector: injector).run(displayName: "Tender")

        XCTAssertEqual(injector.injected, [
            .move(to: ScreenPoint(x: 2124, y: 462), dragging: false),
            .scroll(at: ScreenPoint(x: 1512, y: 0), deltaX: 0, deltaY: 20),
        ])
    }

    func testInputBeforeDisplayIsIgnored() async throws {
        let injector = RecordingInjector()
        let link = ScriptedViewerLink(events: [.input(.text("a")), .input(.pointer(.primaryDown, NormalizedPoint(x: 0, y: 0)))])

        try await makeSession(link: link, injector: injector).run(displayName: "Tender")

        XCTAssertTrue(injector.injected.isEmpty)
    }

    func testTeardownReturnsWindowsBeforeDestroyingDisplay() async throws {
        let display = SpyVirtualDisplay()
        let arranger = FakeWindowArranger(windows: [
            WindowSnapshot(id: WindowID(1), frame: ScreenRect(x: 1600, y: 100, width: 400, height: 300), isFullScreen: false),
        ])
        var movesWhenDestroyed: Int?
        display.onDestroy = { movesWhenDestroyed = arranger.moves.count }
        let link = ScriptedViewerLink(events: [.screen(unfolded)])

        try await makeSession(display: display, link: link, arranger: arranger).run(displayName: "Tender")

        XCTAssertEqual(movesWhenDestroyed, 1)
        let returned = try XCTUnwrap(arranger.frame(of: WindowID(1)))
        XCTAssertTrue(TestDisplays.main.visibleFrame.contains(returned.center))
    }

    private func makeSession(
        display: SpyVirtualDisplay = SpyVirtualDisplay(),
        source: SpyFrameSource = SpyFrameSource(),
        link: ScriptedViewerLink,
        clock: ManualClock = ManualClock(now: 0),
        observer: RecordingLatencyObserver = RecordingLatencyObserver(),
        injector: RecordingInjector = RecordingInjector(),
        arranger: FakeWindowArranger? = nil
    ) -> ViewerSession {
        ViewerSession(
            display: display,
            source: source,
            link: link,
            clock: clock,
            latencyObserver: observer,
            injector: injector,
            windows: WindowShuttle(
                arranger: arranger ?? FakeWindowArranger(),
                layout: FakeDisplayLayout(areas: [TestDisplays.main, TestDisplays.viewer])
            )
        )
    }
}

private enum TestError: Error {
    case dropped
}

private final class SpyVirtualDisplay: VirtualDisplayPort {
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

private final class SpyFrameSource: FrameSourcePort {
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

private final class ScriptedViewerLink: ViewerLinkPort, @unchecked Sendable {
    private let events: [ViewerEvent]
    private let failure: Error?
    var onEvent: (ViewerEvent) -> Void = { _ in }
    var announced: [DisplayGeometry] = []
    var frames: [EncodedFrame] = []
    var closed = false

    init(events: [ViewerEvent], failure: Error? = nil) {
        self.events = events
        self.failure = failure
    }

    func connect() async throws -> AsyncThrowingStream<ViewerEvent, Error> {
        let events = events
        let failure = failure
        let onEvent = onEvent
        var remaining = events.makeIterator()
        return AsyncThrowingStream {
            guard let next = remaining.next() else {
                if let failure {
                    throw failure
                }
                return nil
            }
            onEvent(next)
            return next
        }
    }

    func announceStream(_ geometry: DisplayGeometry) throws {
        announced.append(geometry)
    }

    func accept(_ frame: EncodedFrame) throws {
        frames.append(frame)
    }

    func close() throws {
        closed = true
    }
}

private final class ManualClock: ClockPort, @unchecked Sendable {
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

private final class RecordingLatencyObserver: LatencyObserverPort {
    var summaries: [LatencySummary] = []

    func observe(_ summary: LatencySummary) {
        summaries.append(summary)
    }
}

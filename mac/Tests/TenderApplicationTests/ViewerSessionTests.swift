import Foundation
import TenderDomain
import XCTest
@testable import TenderApplication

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

    private func makeSession(
        display: SpyVirtualDisplay = SpyVirtualDisplay(),
        source: SpyFrameSource = SpyFrameSource(),
        link: ScriptedViewerLink,
        clock: ManualClock = ManualClock(now: 0),
        observer: RecordingLatencyObserver = RecordingLatencyObserver()
    ) -> ViewerSession {
        ViewerSession(display: display, source: source, link: link, clock: clock, latencyObserver: observer)
    }
}

private enum TestError: Error {
    case dropped
}

private final class SpyVirtualDisplay: VirtualDisplayPort {
    var created: [DisplayGeometry] = []
    var reconfigured: [DisplayGeometry] = []
    var destroyed = false

    func create(named name: String, geometry: DisplayGeometry) async throws -> DisplayID {
        created.append(geometry)
        return DisplayID(7)
    }

    func reconfigure(to geometry: DisplayGeometry) async throws {
        reconfigured.append(geometry)
    }

    func destroy() {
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

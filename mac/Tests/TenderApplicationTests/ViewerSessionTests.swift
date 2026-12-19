import Foundation
import TenderDomain
import XCTest
@testable import TenderApplication

@MainActor
final class ViewerSessionTests: XCTestCase {
    private let unfolded = ViewerScreen(widthPixels: 2448, heightPixels: 1848, densityDpi: 420)
    private let cover = ViewerScreen(widthPixels: 1248, heightPixels: 1972, densityDpi: 420)
    private let unfoldedPortrait = ViewerScreen(widthPixels: 1848, heightPixels: 2448, densityDpi: 420)
    private let unfoldedStream = PixelSize(width: 2448, height: 1848)
    private let mirroredUnfoldedStream = PixelSize(width: 2448, height: 1590)
    private let mirror = StreamPreferences(mode: .mirror, textSize: .standard)

    func testFirstScreenCreatesDisplayAndStartsStream() async throws {
        let display = SpyVirtualDisplay()
        let source = SpyFrameSource()
        let link = ScriptedViewerLink(events: [.screen(unfolded)])

        try await makeSession(display: display, source: source, link: link).run(try link.open(), displayName: "Tender")

        XCTAssertEqual(display.created, [DisplayGeometry(widthPoints: 1224, heightPoints: 924, scale: 2)])
        XCTAssertEqual(link.announced, [unfoldedStream])
        XCTAssertEqual(source.started, [unfoldedStream])
        XCTAssertEqual(source.startedDisplays, [TestDisplays.viewerID])
    }

    func testScreenChangeReconfiguresExistingDisplay() async throws {
        let display = SpyVirtualDisplay()
        let source = SpyFrameSource()
        let link = ScriptedViewerLink(events: [.screen(unfolded), .screen(cover)])

        try await makeSession(display: display, source: source, link: link).run(try link.open(), displayName: "Tender")

        let coverGeometry = DisplayGeometry(widthPoints: 624, heightPoints: 986, scale: 2)
        XCTAssertEqual(display.created.count, 1)
        XCTAssertEqual(display.reconfigured, [coverGeometry])
        XCTAssertEqual(link.announced.last, PixelSize(width: 1248, height: 1972))
        XCTAssertEqual(source.started.count, 2)
    }

    func testObserverHearsEachStartedStream() async throws {
        let observer = RecordingSessionObserver()
        let link = ScriptedViewerLink(events: [.screen(unfolded), .screen(unfolded), .screen(cover)])

        try await makeSession(link: link, observer: observer).run(try link.open(), displayName: "Tender")

        XCTAssertEqual(observer.streams, [unfoldedStream, PixelSize(width: 1248, height: 1972)])
    }

    func testRepeatedScreenDoesNotRestartStream() async throws {
        let source = SpyFrameSource()
        let link = ScriptedViewerLink(events: [.screen(unfolded), .screen(unfolded)])

        try await makeSession(source: source, link: link).run(try link.open(), displayName: "Tender")

        XCTAssertEqual(source.started.count, 1)
    }

    func testEncodedFramesGoToLink() async throws {
        let frame = EncodedFrame(payload: Data([1, 2]), isKeyframe: true, presentationTime: 0)
        let link = ScriptedViewerLink(events: [.screen(unfolded)])

        try await makeSession(source: SpyFrameSource(emitOnStart: frame), link: link).run(try link.open(), displayName: "Tender")

        XCTAssertEqual(link.frames, [frame])
    }

    func testKeyframeRequestReachesSource() async throws {
        let source = SpyFrameSource()
        let link = ScriptedViewerLink(events: [.screen(unfolded), .keyframeRequested])

        try await makeSession(source: source, link: link).run(try link.open(), displayName: "Tender")

        XCTAssertEqual(source.keyframeRequests, 1)
    }

    func testReportsLatencyOncePerInterval() async throws {
        let clock = ManualClock(now: 100)
        let observer = RecordingSessionObserver()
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

        try await makeSession(link: link, clock: clock, observer: observer).run(try link.open(), displayName: "Tender")

        XCTAssertEqual(observer.summaries.count, 1)
        let summary = try XCTUnwrap(observer.summaries.first)
        XCTAssertEqual(summary.droppedFrames, 3)
        XCTAssertEqual(summary.renderedFrames, 1)
        XCTAssertEqual(summary.maximum, 0.040, accuracy: 0.0001)
    }

    func testRepeatedImagesAreLeftOutOfLatency() async throws {
        let clock = ManualClock(now: 100)
        let observer = RecordingSessionObserver()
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
            .run(try link.open(), displayName: "Tender")

        let summary = try XCTUnwrap(observer.summaries.first)
        XCTAssertEqual(summary.renderedFrames, 1)
        XCTAssertEqual(summary.maximum, 0.030, accuracy: 0.0001)
    }

    func testDisconnectTearsEverythingDown() async throws {
        let display = SpyVirtualDisplay()
        let link = ScriptedViewerLink(events: [.screen(unfolded)], failure: TestError.dropped)

        do {
            try await makeSession(display: display, link: link).run(try link.open(), displayName: "Tender")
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

        try await makeSession(link: link, injector: injector).run(try link.open(), displayName: "Tender")

        XCTAssertEqual(injector.injected, [
            .move(to: ScreenPoint(x: 2124, y: 462), dragging: false),
            .scroll(at: ScreenPoint(x: 1512, y: 0), deltaX: 0, deltaY: 20),
        ])
    }

    func testInputBeforeDisplayIsIgnored() async throws {
        let injector = RecordingInjector()
        let link = ScriptedViewerLink(events: [.input(.text("a")), .input(.pointer(.primaryDown, NormalizedPoint(x: 0, y: 0)))])

        try await makeSession(link: link, injector: injector).run(try link.open(), displayName: "Tender")

        XCTAssertTrue(injector.injected.isEmpty)
    }

    func testNavigationSendsCommandBracketsWithoutADisplay() async throws {
        let injector = RecordingInjector()
        let link = ScriptedViewerLink(events: [.navigate(.back), .navigate(.forward)])

        try await makeSession(link: link, injector: injector).run(try link.open(), displayName: "Tender")

        XCTAssertEqual(injector.injected, [.key(.leftBracket, .command), .key(.rightBracket, .command)])
    }

    func testMirrorNavigationSendsCommandBrackets() async throws {
        let injector = RecordingInjector()
        let link = ScriptedViewerLink(events: [.screen(unfolded), .navigate(.back)])

        try await makeSession(link: link, injector: injector, preferences: mirror).run(try link.open(), displayName: "Tender")

        XCTAssertEqual(injector.injected, [.key(.leftBracket, .command)])
    }

    func testTeardownReturnsWindowsBeforeDestroyingDisplay() async throws {
        let display = SpyVirtualDisplay()
        let arranger = FakeWindowArranger(windows: [
            WindowSnapshot(id: WindowID(1), frame: ScreenRect(x: 1600, y: 100, width: 400, height: 300), isFullScreen: false),
        ])
        var movesWhenDestroyed: Int?
        display.onDestroy = { movesWhenDestroyed = arranger.moves.count }
        let link = ScriptedViewerLink(events: [.screen(unfolded)])

        try await makeSession(display: display, link: link, arranger: arranger).run(try link.open(), displayName: "Tender")

        XCTAssertEqual(movesWhenDestroyed, 1)
        let returned = try XCTUnwrap(arranger.frame(of: WindowID(1)))
        XCTAssertTrue(TestDisplays.main.visibleFrame.contains(returned.center))
    }

    func testPhoneNameAndAddressesReachTheObserver() async throws {
        let observer = RecordingSessionObserver()
        let addresses = [ViewerEndpoint(host: "192.168.0.10")]
        let link = ScriptedViewerLink(events: [.phoneName("Fold"), .addresses(addresses)])

        try await makeSession(link: link, observer: observer).run(try link.open(), displayName: "Tender")

        XCTAssertEqual(observer.names, ["Fold"])
        XCTAssertEqual(observer.addresses, [addresses])
    }

    func testLargerTextGivesFewerPointsAtTheSamePixelStream() async throws {
        let display = SpyVirtualDisplay()
        let source = SpyFrameSource()
        let link = ScriptedViewerLink(events: [.screen(unfolded)])

        try await makeSession(display: display, source: source, link: link, preferences: StreamPreferences(mode: .extend, textSize: .larger))
            .run(try link.open(), displayName: "Tender")

        XCTAssertEqual(display.created, [DisplayGeometry(widthPoints: 979, heightPoints: 739, scale: 2)])
        XCTAssertEqual(link.announced, [unfoldedStream])
        XCTAssertEqual(source.started, [unfoldedStream])
    }

    func testMoreSpaceGivesMorePointsAtTheSamePixelStream() async throws {
        let display = SpyVirtualDisplay()
        let source = SpyFrameSource()
        let link = ScriptedViewerLink(events: [.screen(unfolded)])

        try await makeSession(display: display, source: source, link: link, preferences: StreamPreferences(mode: .extend, textSize: .moreSpace))
            .run(try link.open(), displayName: "Tender")

        XCTAssertEqual(display.created, [DisplayGeometry(widthPoints: 1632, heightPoints: 1232, scale: 2)])
        XCTAssertEqual(source.started, [unfoldedStream])
    }

    func testInputMapsStreamPixelsOntoDisplayPointsWhenTextSizeDiffers() async throws {
        let injector = RecordingInjector()
        let link = ScriptedViewerLink(events: [
            .screen(unfolded),
            .input(.pointer(.move, NormalizedPoint(x: 0.5, y: 0.5))),
            .input(.scroll(NormalizedPoint(x: 0, y: 0), deltaX: 0, deltaY: 60)),
        ])

        try await makeSession(link: link, injector: injector, preferences: StreamPreferences(mode: .extend, textSize: .moreSpace))
            .run(try link.open(), displayName: "Tender")

        XCTAssertEqual(injector.injected, [
            .move(to: ScreenPoint(x: 2328, y: 616), dragging: false),
            .scroll(at: ScreenPoint(x: 1512, y: 0), deltaX: 0, deltaY: 40),
        ])
    }

    func testRotationSwapsTheExtendedDisplay() async throws {
        let display = SpyVirtualDisplay()
        let link = ScriptedViewerLink(events: [.screen(unfolded), .screen(unfoldedPortrait)])

        try await makeSession(display: display, link: link).run(try link.open(), displayName: "Tender")

        XCTAssertEqual(display.created, [DisplayGeometry(widthPoints: 1224, heightPoints: 924, scale: 2)])
        XCTAssertEqual(display.reconfigured, [DisplayGeometry(widthPoints: 924, heightPoints: 1224, scale: 2)])
        XCTAssertEqual(link.announced, [unfoldedStream, PixelSize(width: 1848, height: 2448)])
    }

    func testMirrorCapturesTheMainDisplayWithoutAVirtualDisplay() async throws {
        let display = SpyVirtualDisplay()
        let source = SpyFrameSource()
        let observer = RecordingSessionObserver()
        let link = ScriptedViewerLink(events: [.screen(unfolded)])

        try await makeSession(display: display, source: source, link: link, observer: observer, preferences: mirror)
            .run(try link.open(), displayName: "Tender")

        XCTAssertEqual(display.created, [])
        XCTAssertFalse(display.destroyed)
        XCTAssertEqual(source.startedDisplays, [TestDisplays.mainID])
        XCTAssertEqual(source.started, [mirroredUnfoldedStream])
        XCTAssertEqual(link.announced, [mirroredUnfoldedStream])
        XCTAssertEqual(observer.streams, [mirroredUnfoldedStream])
    }

    func testMirrorRefitsTheStreamWhenThePhoneRotates() async throws {
        let source = SpyFrameSource()
        let link = ScriptedViewerLink(events: [.screen(unfolded), .screen(unfoldedPortrait), .screen(cover)])

        try await makeSession(source: source, link: link, preferences: mirror).run(try link.open(), displayName: "Tender")

        XCTAssertEqual(link.announced, [
            mirroredUnfoldedStream,
            PixelSize(width: 1848, height: 1200),
            PixelSize(width: 1248, height: 810),
        ])
        XCTAssertEqual(source.startedDisplays, [TestDisplays.mainID, TestDisplays.mainID, TestDisplays.mainID])
    }

    func testMirrorInputLandsOnTheMainDisplay() async throws {
        let injector = RecordingInjector()
        let link = ScriptedViewerLink(events: [
            .screen(unfolded),
            .input(.pointer(.move, NormalizedPoint(x: 0.5, y: 0.5))),
            .input(.scroll(NormalizedPoint(x: 1, y: 0), deltaX: 68, deltaY: 0)),
        ])

        try await makeSession(link: link, injector: injector, preferences: mirror).run(try link.open(), displayName: "Tender")

        XCTAssertEqual(injector.injected, [
            .move(to: ScreenPoint(x: 756, y: 491), dragging: false),
            .scroll(at: ScreenPoint(x: 1511, y: 0), deltaX: 42, deltaY: 0),
        ])
    }

    func testMirrorKeepsKeyframeRequestsAndLatency() async throws {
        let clock = ManualClock(now: 100)
        let source = SpyFrameSource()
        let observer = RecordingSessionObserver()
        let link = ScriptedViewerLink(events: [
            .screen(unfolded),
            .keyframeRequested,
            .framesDropped(0),
            .frameRendered(presentationTime: 100 + ViewerSession.latencyReportInterval - 0.025),
        ])
        link.onEvent = { event in
            if case .framesDropped = event {
                clock.advance(by: ViewerSession.latencyReportInterval)
            }
        }

        try await makeSession(source: source, link: link, clock: clock, observer: observer, preferences: mirror)
            .run(try link.open(), displayName: "Tender")

        XCTAssertEqual(source.keyframeRequests, 1)
        XCTAssertEqual(try XCTUnwrap(observer.summaries.first).median, 0.025, accuracy: 0.0001)
    }

    func testMirrorTeardownLeavesWindowsAlone() async throws {
        let arranger = FakeWindowArranger(windows: [
            WindowSnapshot(id: WindowID(1), frame: ScreenRect(x: 100, y: 100, width: 400, height: 300), isFullScreen: false),
        ])
        let link = ScriptedViewerLink(events: [.screen(unfolded)])

        try await makeSession(link: link, arranger: arranger, preferences: mirror).run(try link.open(), displayName: "Tender")

        XCTAssertTrue(arranger.moves.isEmpty)
        XCTAssertTrue(link.closed)
    }

    func testMirrorWithoutMainDisplayEndsTheSession() async throws {
        let link = ScriptedViewerLink(events: [.screen(unfolded)])

        do {
            try await makeSession(link: link, mainDisplay: FakeMainDisplay(nil), preferences: mirror)
                .run(try link.open(), displayName: "Tender")
            XCTFail("expected run to throw")
        } catch {
            XCTAssertEqual(error as? ViewerSessionError, .mainDisplayUnavailable)
        }
        XCTAssertTrue(link.closed)
    }

    func testWindowShortcutsDoNothingWhileMirroring() async throws {
        let arranger = FakeWindowArranger(
            windows: [WindowSnapshot(id: WindowID(1), frame: ScreenRect(x: 100, y: 100, width: 400, height: 300), isFullScreen: false)],
            focused: WindowID(1)
        )
        let windows = makeWindows(arranger: arranger)
        let source = SpyFrameSource()
        let (events, phone) = AsyncThrowingStream.makeStream(of: ViewerEvent.self)
        let session = makeSession(source: source, link: ScriptedViewerLink(events: []), windows: windows, preferences: mirror)
        let run = Task { try await session.run(events, displayName: "Tender") }

        phone.yield(.screen(unfolded))
        try await waitUntil { source.started.count == 1 }
        await windows.sendFocusedWindow()
        await windows.returnFocusedWindow()
        phone.finish()
        try await run.value

        XCTAssertTrue(arranger.moves.isEmpty)
    }

    func testSwitchingToMirrorReturnsWindowsAndDropsTheVirtualDisplay() async throws {
        let display = SpyVirtualDisplay()
        let source = SpyFrameSource()
        let link = ScriptedViewerLink(events: [])
        let arranger = FakeWindowArranger(windows: [
            WindowSnapshot(id: WindowID(1), frame: ScreenRect(x: 1600, y: 100, width: 400, height: 300), isFullScreen: false),
        ])
        var movesWhenDestroyed: Int?
        display.onDestroy = { movesWhenDestroyed = arranger.moves.count }
        let (events, phone) = AsyncThrowingStream.makeStream(of: ViewerEvent.self)
        let session = makeSession(display: display, source: source, link: link, arranger: arranger)
        let run = Task { try await session.run(events, displayName: "Tender") }

        phone.yield(.screen(unfolded))
        try await waitUntil { source.started.count == 1 }
        session.apply(mirror)
        try await waitUntil { source.started.count == 2 }

        XCTAssertTrue(display.destroyed)
        XCTAssertEqual(movesWhenDestroyed, 1)
        XCTAssertEqual(source.stops, 1)
        XCTAssertEqual(source.startedDisplays, [TestDisplays.viewerID, TestDisplays.mainID])
        XCTAssertEqual(link.announced, [unfoldedStream, mirroredUnfoldedStream])

        session.apply(.standard)
        try await waitUntil { source.started.count == 3 }
        XCTAssertEqual(display.created.count, 2)
        XCTAssertEqual(link.announced.last, unfoldedStream)
        phone.finish()
        try await run.value
    }

    func testChangingTextSizeReconfiguresTheDisplayAndKeepsTheStreamSize() async throws {
        let display = SpyVirtualDisplay()
        let source = SpyFrameSource()
        let link = ScriptedViewerLink(events: [])
        let (events, phone) = AsyncThrowingStream.makeStream(of: ViewerEvent.self)
        let session = makeSession(display: display, source: source, link: link)
        let run = Task { try await session.run(events, displayName: "Tender") }

        phone.yield(.screen(unfolded))
        try await waitUntil { source.started.count == 1 }
        session.apply(StreamPreferences(mode: .extend, textSize: .larger))
        try await waitUntil { source.started.count == 2 }

        XCTAssertEqual(display.created.count, 1)
        XCTAssertEqual(display.reconfigured, [DisplayGeometry(widthPoints: 979, heightPoints: 739, scale: 2)])
        XCTAssertEqual(source.started, [unfoldedStream, unfoldedStream])
        phone.finish()
        try await run.value
    }

    func testUnchangedPreferencesDoNotRestartTheStream() async throws {
        let source = SpyFrameSource()
        let (events, phone) = AsyncThrowingStream.makeStream(of: ViewerEvent.self)
        let session = makeSession(source: source, link: ScriptedViewerLink(events: []))
        let run = Task { try await session.run(events, displayName: "Tender") }

        phone.yield(.screen(unfolded))
        try await waitUntil { source.started.count == 1 }
        session.apply(.standard)
        session.apply(StreamPreferences(mode: .extend, textSize: .larger))
        session.apply(.standard)
        try await waitUntil { source.started.count == 3 }
        phone.finish()
        try await run.value

        XCTAssertEqual(source.started.count, 3)
    }

    func testPreferencesBeforeTheFirstScreenWaitForIt() async throws {
        let display = SpyVirtualDisplay()
        let source = SpyFrameSource()
        let (events, phone) = AsyncThrowingStream.makeStream(of: ViewerEvent.self)
        let session = makeSession(display: display, source: source, link: ScriptedViewerLink(events: []))
        session.apply(mirror)
        let run = Task { try await session.run(events, displayName: "Tender") }

        try await settle()
        XCTAssertTrue(source.started.isEmpty)
        phone.yield(.screen(unfolded))
        try await waitUntil { source.started.count == 1 }
        phone.finish()
        try await run.value

        XCTAssertEqual(display.created, [])
        XCTAssertEqual(source.started, [mirroredUnfoldedStream])
    }

    private func makeSession(
        display: SpyVirtualDisplay = SpyVirtualDisplay(),
        source: SpyFrameSource = SpyFrameSource(),
        link: ScriptedViewerLink,
        clock: ManualClock = ManualClock(now: 0),
        observer: RecordingSessionObserver? = nil,
        injector: RecordingInjector = RecordingInjector(),
        cursor: FakeCursor = FakeCursor(),
        arranger: FakeWindowArranger? = nil,
        mainDisplay: FakeMainDisplay = FakeMainDisplay(),
        windows: WindowShuttle? = nil,
        preferences: StreamPreferences = .standard
    ) -> ViewerSession {
        ViewerSession(
            display: display,
            mainDisplay: mainDisplay,
            source: source,
            link: link,
            clock: clock,
            observer: observer ?? RecordingSessionObserver(),
            injector: injector,
            cursor: cursor,
            windows: windows ?? makeWindows(arranger: arranger ?? FakeWindowArranger()),
            preferences: preferences
        )
    }

    private func makeWindows(arranger: FakeWindowArranger) -> WindowShuttle {
        WindowShuttle(arranger: arranger, layout: FakeDisplayLayout(areas: [TestDisplays.main, TestDisplays.viewer]))
    }

    private func waitUntil(
        _ condition: @MainActor () -> Bool,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        for _ in 0..<2_000 {
            if condition() {
                return
            }
            try await Task.sleep(nanoseconds: 1_000_000)
        }
        XCTFail("condition not met in time", file: file, line: line)
    }

    private func settle() async throws {
        try await Task.sleep(nanoseconds: 50_000_000)
    }
}

private enum TestError: Error {
    case dropped
}

private final class ScriptedViewerLink: ViewerLinkPort, @unchecked Sendable {
    private let events: [ViewerEvent]
    private let failure: Error?
    var onEvent: (ViewerEvent) -> Void = { _ in }
    var announced: [PixelSize] = []
    var frames: [EncodedFrame] = []
    var closed = false

    init(events: [ViewerEvent], failure: Error? = nil) {
        self.events = events
        self.failure = failure
    }

    func authenticate() async throws -> AuthenticatedPhone {
        AuthenticatedPhone(phone: TestPhones.fold.id, key: TestPhones.fold.key)
    }

    func open() throws -> AsyncThrowingStream<ViewerEvent, Error> {
        let events = events
        let failure = failure
        let onEvent = onEvent
        var remaining = events.makeIterator()
        return AsyncThrowingStream<ViewerEvent, Error> {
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

    func announceStream(_ stream: PixelSize) throws {
        announced.append(stream)
    }

    func accept(_ frame: EncodedFrame) throws {
        frames.append(frame)
    }

    func close() throws {
        closed = true
    }
}

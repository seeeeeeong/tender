import Foundation
import TenderDomain
import XCTest
@testable import TenderApplication

final class ViewerSessionTests: XCTestCase {
    private let unfolded = ViewerScreen(widthPixels: 2184, heightPixels: 1968, densityDpi: 374)
    private let cover = ViewerScreen(widthPixels: 2520, heightPixels: 1080, densityDpi: 374)

    func testFirstScreenCreatesDisplayAndStartsStream() async throws {
        let display = SpyVirtualDisplay()
        let source = SpyFrameSource()
        let link = ScriptedViewerLink(screens: [unfolded])
        let session = ViewerSession(display: display, source: source, link: link)

        try await session.run(displayName: "Tender")

        let expected = DisplayGeometry(widthPoints: 1092, heightPoints: 984, scale: 2)
        XCTAssertEqual(display.created, [expected])
        XCTAssertEqual(link.announced, [expected])
        XCTAssertEqual(source.started, [expected])
    }

    func testScreenChangeReconfiguresExistingDisplay() async throws {
        let display = SpyVirtualDisplay()
        let source = SpyFrameSource()
        let link = ScriptedViewerLink(screens: [unfolded, cover])
        let session = ViewerSession(display: display, source: source, link: link)

        try await session.run(displayName: "Tender")

        let coverGeometry = DisplayGeometry(widthPoints: 1260, heightPoints: 540, scale: 2)
        XCTAssertEqual(display.created.count, 1)
        XCTAssertEqual(display.reconfigured, [coverGeometry])
        XCTAssertEqual(link.announced.last, coverGeometry)
        XCTAssertEqual(source.started.count, 2)
        XCTAssertGreaterThanOrEqual(source.stopCount, 2)
    }

    func testRepeatedScreenDoesNotRestartStream() async throws {
        let source = SpyFrameSource()
        let link = ScriptedViewerLink(screens: [unfolded, unfolded])
        let session = ViewerSession(display: SpyVirtualDisplay(), source: source, link: link)

        try await session.run(displayName: "Tender")

        XCTAssertEqual(source.started.count, 1)
    }

    func testEncodedFramesGoToLink() async throws {
        let frame = EncodedFrame(payload: Data([1, 2]), isKeyframe: true, presentationTime: 0)
        let source = SpyFrameSource(emitOnStart: frame)
        let link = ScriptedViewerLink(screens: [unfolded])
        let session = ViewerSession(display: SpyVirtualDisplay(), source: source, link: link)

        try await session.run(displayName: "Tender")

        XCTAssertEqual(link.frames, [frame])
    }

    func testDisconnectTearsEverythingDown() async throws {
        let display = SpyVirtualDisplay()
        let link = ScriptedViewerLink(screens: [unfolded], failure: TestError.dropped)
        let session = ViewerSession(display: display, source: SpyFrameSource(), link: link)

        do {
            try await session.run(displayName: "Tender")
            XCTFail("expected run to throw")
        } catch {
            XCTAssertEqual(error as? TestError, .dropped)
        }
        XCTAssertTrue(display.destroyed)
        XCTAssertTrue(link.closed)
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
    var stopCount = 0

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

    func stop() async {
        stopCount += 1
    }
}

private final class ScriptedViewerLink: ViewerLinkPort, @unchecked Sendable {
    private let screens: [ViewerScreen]
    private let failure: Error?
    var announced: [DisplayGeometry] = []
    var frames: [EncodedFrame] = []
    var closed = false

    init(screens: [ViewerScreen], failure: Error? = nil) {
        self.screens = screens
        self.failure = failure
    }

    func connect() async throws -> AsyncThrowingStream<ViewerScreen, Error> {
        let screens = screens
        let failure = failure
        return AsyncThrowingStream { continuation in
            screens.forEach { continuation.yield($0) }
            continuation.finish(throwing: failure)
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

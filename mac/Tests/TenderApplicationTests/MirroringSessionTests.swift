import Foundation
import TenderDomain
import XCTest
@testable import TenderApplication

final class MirroringSessionTests: XCTestCase {
    private let geometry = DisplayGeometry(widthPoints: 1092, heightPoints: 984, scale: 2)

    func testStartCreatesDisplayAndForwardsFramesToSink() async throws {
        let display = FakeVirtualDisplay()
        let source = FakeFrameSource()
        let sink = RecordingSink()
        let session = MirroringSession(display: display, source: source, sink: sink)

        let displayID = try await session.start(named: "Tender", geometry: geometry)
        source.emit(EncodedFrame(payload: Data([1]), isKeyframe: true, presentationTime: 0))

        XCTAssertEqual(displayID, FakeVirtualDisplay.id)
        XCTAssertEqual(display.createdGeometry, geometry)
        XCTAssertEqual(source.startedDisplay, FakeVirtualDisplay.id)
        XCTAssertEqual(sink.frames.count, 1)
    }

    func testStopReleasesSourceDisplayAndSink() async throws {
        let display = FakeVirtualDisplay()
        let source = FakeFrameSource()
        let sink = RecordingSink()
        let session = MirroringSession(display: display, source: source, sink: sink)

        _ = try await session.start(named: "Tender", geometry: geometry)
        try await session.stop()

        XCTAssertTrue(source.stopped)
        XCTAssertTrue(display.destroyed)
        XCTAssertTrue(sink.closed)
    }

    func testFailedSourceStartDestroysDisplay() async {
        let display = FakeVirtualDisplay()
        let source = FakeFrameSource(startError: TestError.sourceUnavailable)
        let session = MirroringSession(display: display, source: source, sink: RecordingSink())

        do {
            _ = try await session.start(named: "Tender", geometry: geometry)
            XCTFail("expected start to throw")
        } catch {
            XCTAssertEqual(error as? TestError, .sourceUnavailable)
        }
        XCTAssertTrue(display.destroyed)
    }

    func testStopReportsFirstSinkFailure() async throws {
        let source = FakeFrameSource()
        let sink = RecordingSink(acceptError: TestError.diskFull)
        let session = MirroringSession(display: FakeVirtualDisplay(), source: source, sink: sink)

        _ = try await session.start(named: "Tender", geometry: geometry)
        source.emit(EncodedFrame(payload: Data([1]), isKeyframe: true, presentationTime: 0))

        do {
            try await session.stop()
            XCTFail("expected stop to throw")
        } catch {
            XCTAssertEqual(error as? TestError, .diskFull)
        }
    }
}

private enum TestError: Error {
    case sourceUnavailable
    case diskFull
}

private final class FakeVirtualDisplay: VirtualDisplayPort {
    static let id = DisplayID(42)
    var createdGeometry: DisplayGeometry?
    var destroyed = false

    func create(named name: String, geometry: DisplayGeometry) async throws -> DisplayID {
        createdGeometry = geometry
        return Self.id
    }

    func reconfigure(to geometry: DisplayGeometry) async throws {}

    func globalFrame() -> ScreenRect? {
        nil
    }

    func destroy() {
        destroyed = true
    }
}

private final class FakeFrameSource: FrameSourcePort {
    private let startError: Error?
    private var deliver: (@Sendable (EncodedFrame) -> Void)?
    var startedDisplay: DisplayID?
    var stopped = false

    init(startError: Error? = nil) {
        self.startError = startError
    }

    func start(
        display: DisplayID,
        geometry: DisplayGeometry,
        deliver: @escaping @Sendable (EncodedFrame) -> Void
    ) async throws {
        if let startError {
            throw startError
        }
        startedDisplay = display
        self.deliver = deliver
    }

    func requestKeyframe() {}

    func stop() async {
        stopped = true
    }

    func emit(_ frame: EncodedFrame) {
        deliver?(frame)
    }
}

private final class RecordingSink: FrameSinkPort, @unchecked Sendable {
    private let acceptError: Error?
    var frames: [EncodedFrame] = []
    var closed = false

    init(acceptError: Error? = nil) {
        self.acceptError = acceptError
    }

    func accept(_ frame: EncodedFrame) throws {
        if let acceptError {
            throw acceptError
        }
        frames.append(frame)
    }

    func close() throws {
        closed = true
    }
}

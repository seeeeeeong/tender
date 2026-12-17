import XCTest
@testable import TenderAdapters

final class FrameGateTests: XCTestCase {
    func testSendsWhileUnderLimit() {
        var gate = FrameGate(maxInFlight: 2)

        XCTAssertEqual(gate.admit(isKeyframe: true), .send)
        XCTAssertEqual(gate.admit(isKeyframe: false), .send)
    }

    func testDropsWhenLimitReached() {
        var gate = FrameGate(maxInFlight: 1)

        _ = gate.admit(isKeyframe: true)

        XCTAssertEqual(gate.admit(isKeyframe: false), .drop)
    }

    func testDropsDeltaFramesUntilKeyframeAfterBackup() {
        var gate = FrameGate(maxInFlight: 1)
        _ = gate.admit(isKeyframe: true)
        _ = gate.admit(isKeyframe: false)
        _ = gate.complete()

        XCTAssertEqual(gate.admit(isKeyframe: false), .drop)
        XCTAssertEqual(gate.admit(isKeyframe: true), .send)
        _ = gate.complete()
        XCTAssertEqual(gate.admit(isKeyframe: false), .send)
    }

    func testRequestsKeyframeOnceWhenQueueDrains() {
        var gate = FrameGate(maxInFlight: 2)
        _ = gate.admit(isKeyframe: true)
        _ = gate.admit(isKeyframe: false)
        _ = gate.admit(isKeyframe: false)
        _ = gate.admit(isKeyframe: false)

        XCTAssertEqual(gate.complete(), .init(requestKeyframe: false, droppedFrames: 0))
        XCTAssertEqual(gate.complete(), .init(requestKeyframe: true, droppedFrames: 2))
        _ = gate.admit(isKeyframe: false)
        XCTAssertEqual(gate.complete(), .init(requestKeyframe: false, droppedFrames: 0))
    }

    func testNoKeyframeRequestWithoutDrops() {
        var gate = FrameGate(maxInFlight: 2)
        _ = gate.admit(isKeyframe: true)

        XCTAssertEqual(gate.complete(), .init(requestKeyframe: false, droppedFrames: 0))
    }
}

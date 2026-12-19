import TenderDomain
import TenderProtocol
import XCTest
@testable import TenderAdapters

final class ViewerInputTranslatorTests: XCTestCase {
    func testPointerNormalizesCoordinates() {
        XCTAssertEqual(
            ViewerInputTranslator.input(from: .pointer(action: 1, x: 65535, y: 0)),
            .pointer(.primaryDown, NormalizedPoint(x: 1, y: 0))
        )
    }

    func testMapsEveryPointerAction() {
        let actions = (0...3).compactMap { ViewerInputTranslator.input(from: .pointer(action: UInt8($0), x: 0, y: 0)) }
        let origin = NormalizedPoint(x: 0, y: 0)

        XCTAssertEqual(actions, [
            .pointer(.move, origin),
            .pointer(.primaryDown, origin),
            .pointer(.primaryUp, origin),
            .pointer(.secondaryClick, origin),
        ])
    }

    func testDropsUnknownPointerActionAndKey() {
        XCTAssertNil(ViewerInputTranslator.input(from: .pointer(action: 9, x: 0, y: 0)))
        XCTAssertNil(ViewerInputTranslator.input(from: .keyInput(key: 0, modifiers: 0)))
    }

    func testScrollKeepsSignedDeltas() {
        XCTAssertEqual(
            ViewerInputTranslator.input(from: .scroll(x: 0, y: 65535, deltaX: -10, deltaY: 40)),
            .scroll(NormalizedPoint(x: 0, y: 1), deltaX: -10, deltaY: 40)
        )
    }

    func testKeyWithModifierBits() {
        XCTAssertEqual(ViewerInputTranslator.input(from: .keyInput(key: 2, modifiers: 9)), .key(.enter, [.shift, .command]))
        XCTAssertEqual(ViewerInputTranslator.input(from: .keyInput(key: 9, modifiers: 6)), .key(.forwardDelete, [.control, .option]))
    }

    func testMapsEveryKey() {
        let keys = (1...9).compactMap { raw -> Key? in
            guard case let .key(key, _) = ViewerInputTranslator.input(from: .keyInput(key: UInt8(raw), modifiers: 0)) else {
                return nil
            }
            return key
        }

        XCTAssertEqual(keys, [.backspace, .enter, .tab, .escape, .left, .right, .up, .down, .forwardDelete])
    }

    func testTextPassesThrough() {
        XCTAssertEqual(ViewerInputTranslator.input(from: .textInput("한abc")), .text("한abc"))
    }

    func testIgnoresNonInputMessages() {
        XCTAssertNil(ViewerInputTranslator.input(from: .keyframeRequest))
        XCTAssertNil(ViewerInputTranslator.trackpad(from: .keyframeRequest))
        XCTAssertNil(ViewerInputTranslator.input(from: .pointerDelta(deltaX: 1, deltaY: 1)))
        XCTAssertNil(ViewerInputTranslator.navigation(from: .keyframeRequest))
        XCTAssertNil(ViewerInputTranslator.input(from: .navigate(direction: 1)))
        XCTAssertNil(ViewerInputTranslator.trackpad(from: .navigate(direction: 1)))
    }

    func testPointerDeltaKeepsSignedQuarterDensityPixels() {
        XCTAssertEqual(ViewerInputTranslator.trackpad(from: .pointerDelta(deltaX: -10, deltaY: 40)), .move(deltaX: -10, deltaY: 40))
    }

    func testMapsEveryCursorButtonAndDropsUnknown() {
        let buttons = (0...4).compactMap { ViewerInputTranslator.trackpad(from: .cursorButton(action: UInt8($0))) }

        XCTAssertEqual(buttons, [.button(.primaryDown), .button(.primaryUp), .button(.secondaryClick)])
    }

    func testCursorScrollKeepsSignedDeltas() {
        XCTAssertEqual(ViewerInputTranslator.trackpad(from: .cursorScroll(deltaX: 0, deltaY: -80)), .scroll(deltaX: 0, deltaY: -80))
    }

    func testMapsEveryNavigationDirectionAndDropsUnknown() {
        let directions = (0...3).compactMap { ViewerInputTranslator.navigation(from: .navigate(direction: UInt8($0))) }

        XCTAssertEqual(directions, [.back, .forward])
    }
}

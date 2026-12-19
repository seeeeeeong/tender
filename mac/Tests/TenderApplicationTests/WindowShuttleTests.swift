import TenderDomain
import XCTest
@testable import TenderApplication

final class WindowShuttleTests: XCTestCase {
    private let windowID = WindowID(1)
    private let mainWindowFrame = ScreenRect(x: 100, y: 133, width: 800, height: 600)

    @MainActor
    func testSendMovesFocusedWindowOntoViewerKeepingRelativePosition() async {
        let arranger = FakeWindowArranger(windows: [window(mainWindowFrame)], focused: windowID)
        let shuttle = makeShuttle(arranger)
        shuttle.attach(TestDisplays.viewerID)

        await shuttle.sendFocusedWindow()

        let frame = arranger.frame(of: windowID)
        XCTAssertEqual(frame?.x ?? 0, 1512 + 424 * 100.0 / 712, accuracy: 0.001)
        XCTAssertEqual(frame?.y ?? 0, 24 + 300 * 100.0 / 349, accuracy: 0.001)
        XCTAssertEqual(frame?.width, 800)
        XCTAssertEqual(frame?.height, 600)
    }

    @MainActor
    func testSendClampsLargeWindowIntoViewer() async {
        let large = ScreenRect(x: 0, y: 33, width: 1512, height: 949)
        let arranger = FakeWindowArranger(windows: [window(large)], focused: windowID)
        let shuttle = makeShuttle(arranger)
        shuttle.attach(TestDisplays.viewerID)

        await shuttle.sendFocusedWindow()

        XCTAssertEqual(arranger.frame(of: windowID), TestDisplays.viewer.visibleFrame)
    }

    @MainActor
    func testSendDoesNothingWithoutViewerDisplay() async {
        let arranger = FakeWindowArranger(windows: [window(mainWindowFrame)], focused: windowID)

        await makeShuttle(arranger).sendFocusedWindow()

        XCTAssertTrue(arranger.moves.isEmpty)
    }

    @MainActor
    func testSendLeavesFullScreenBeforeMoving() async {
        let arranger = FakeWindowArranger(
            windows: [WindowSnapshot(id: windowID, frame: TestDisplays.main.frame, isFullScreen: true)],
            focused: windowID
        )
        arranger.frameAfterLeavingFullScreen[windowID] = mainWindowFrame
        let shuttle = makeShuttle(arranger)
        shuttle.attach(TestDisplays.viewerID)

        await shuttle.sendFocusedWindow()

        XCTAssertEqual(arranger.leftFullScreen, [windowID])
        XCTAssertEqual(arranger.moves.count, 1)
        XCTAssertEqual(arranger.frame(of: windowID)?.width, 800)
    }

    @MainActor
    func testSendSkipsFullScreenWindowThatDoesNotLeave() async {
        let arranger = FakeWindowArranger(
            windows: [WindowSnapshot(id: windowID, frame: TestDisplays.main.frame, isFullScreen: true)],
            focused: windowID
        )
        let shuttle = makeShuttle(arranger)
        shuttle.attach(TestDisplays.viewerID)

        await shuttle.sendFocusedWindow()

        XCTAssertTrue(arranger.moves.isEmpty)
    }

    @MainActor
    func testReturnRestoresOriginalFrame() async {
        let arranger = FakeWindowArranger(windows: [window(mainWindowFrame)], focused: windowID)
        let shuttle = makeShuttle(arranger)
        shuttle.attach(TestDisplays.viewerID)

        await shuttle.sendFocusedWindow()
        await shuttle.returnFocusedWindow()

        XCTAssertEqual(arranger.frame(of: windowID), mainWindowFrame)
    }

    @MainActor
    func testReturnIgnoresWindowNotOnViewer() async {
        let arranger = FakeWindowArranger(windows: [window(mainWindowFrame)], focused: windowID)
        let shuttle = makeShuttle(arranger)
        shuttle.attach(TestDisplays.viewerID)

        await shuttle.returnFocusedWindow()

        XCTAssertTrue(arranger.moves.isEmpty)
    }

    @MainActor
    func testReleaseMovesForeignWindowsToMainDisplayClamped() async {
        let onViewer = ScreenRect(x: 1512, y: 24, width: 1224, height: 900)
        let otherID = WindowID(2)
        let arranger = FakeWindowArranger(windows: [
            window(onViewer),
            WindowSnapshot(id: otherID, frame: mainWindowFrame, isFullScreen: false),
        ])
        let shuttle = makeShuttle(arranger)
        shuttle.attach(TestDisplays.viewerID)

        await shuttle.releaseDisplay()

        XCTAssertEqual(arranger.moves.map(\.0), [windowID])
        XCTAssertEqual(arranger.frame(of: windowID), ScreenRect(x: 0, y: 33, width: 1224, height: 900))
    }

    @MainActor
    func testReleaseRestoresSentWindowsAndLeavesFullScreen() async {
        let arranger = FakeWindowArranger(windows: [window(mainWindowFrame)], focused: windowID)
        let shuttle = makeShuttle(arranger)
        shuttle.attach(TestDisplays.viewerID)
        await shuttle.sendFocusedWindow()
        arranger.windowsByID[windowID] = WindowSnapshot(id: windowID, frame: TestDisplays.viewer.frame, isFullScreen: true)
        arranger.frameAfterLeavingFullScreen[windowID] = ScreenRect(x: 1600, y: 100, width: 800, height: 600)

        await shuttle.releaseDisplay()

        XCTAssertEqual(arranger.leftFullScreen, [windowID])
        XCTAssertEqual(arranger.frame(of: windowID), mainWindowFrame)
    }

    @MainActor
    func testShortcutsTriggerSendAndReturn() async throws {
        let arranger = FakeWindowArranger(windows: [window(mainWindowFrame)], focused: windowID)
        let hotkeys = RecordingHotkeys()
        let shuttle = makeShuttle(arranger)
        try shuttle.bindShortcuts(to: hotkeys)
        shuttle.attach(TestDisplays.viewerID)

        await hotkeys.press(KeyChord(key: .right, modifiers: [.control, .option, .command]))
        XCTAssertEqual(arranger.moves.count, 1)
        await hotkeys.press(KeyChord(key: .left, modifiers: [.control, .option, .command]))

        XCTAssertEqual(arranger.frame(of: windowID), mainWindowFrame)
    }

    private func window(_ frame: ScreenRect) -> WindowSnapshot {
        WindowSnapshot(id: windowID, frame: frame, isFullScreen: false)
    }

    @MainActor
    private func makeShuttle(_ arranger: FakeWindowArranger) -> WindowShuttle {
        WindowShuttle(arranger: arranger, layout: FakeDisplayLayout(areas: [TestDisplays.main, TestDisplays.viewer]))
    }
}

import Foundation
import TenderDomain
import XCTest
@testable import TenderApplication

@MainActor
final class PhoneScreenControllerTests: XCTestCase {
    private let fold = AttachedPhone(serial: "R5CX10", model: "SM F971N")
    private let tablet = AttachedPhone(serial: "emulator-5554")

    func testStartsCheckingUntilRefreshed() {
        XCTAssertEqual(makeController(FakePhoneScreen()).state, .checking)
    }

    func testMissingToolsAreReported() async {
        let screen = FakePhoneScreen(availability: .scrcpyMissing)
        let controller = makeController(screen)

        await controller.refresh()
        XCTAssertEqual(controller.state, .scrcpyMissing)

        screen.availabilityResult = .adbMissing
        await controller.refresh()
        XCTAssertEqual(controller.state, .adbMissing)
        XCTAssertEqual(screen.deviceQueries, 0)
    }

    func testRefreshListsAttachedPhones() async {
        let controller = makeController(FakePhoneScreen(phones: [fold, tablet]))

        await controller.refresh()

        XCTAssertEqual(controller.state, .ready([fold, tablet]))
    }

    func testShowStartsScrcpyOnMainDisplayWithPhoneTitle() async {
        let screen = FakePhoneScreen(phones: [fold])
        let controller = makeController(screen)
        await controller.refresh()

        controller.show(fold)

        XCTAssertEqual(screen.started, [PhoneScreenWindow(
            serial: "R5CX10",
            title: "Phone",
            frame: ScreenRect(x: 64, y: 64, width: 1384, height: 854)
        )])
        XCTAssertEqual(controller.state, .showing(fold))
    }

    func testShowWithoutDisplaysLeavesPlacementToScrcpy() async {
        let screen = FakePhoneScreen(phones: [fold])
        let controller = makeController(screen, displays: [])
        await controller.refresh()

        controller.show(fold)

        XCTAssertNil(screen.started.first?.frame)
    }

    func testNeverPlacesWindowOnTenderDisplayEvenWhenItIsPrimary() async {
        let screen = FakePhoneScreen(phones: [fold])
        let primaryViewer = DisplayArea(
            id: TestDisplays.viewerID,
            frame: ScreenRect(x: 0, y: 0, width: 1224, height: 924),
            visibleFrame: ScreenRect(x: 0, y: 24, width: 1224, height: 900),
            isMain: true
        )
        let builtIn = DisplayArea(
            id: TestDisplays.mainID,
            frame: ScreenRect(x: -1512, y: 0, width: 1512, height: 982),
            visibleFrame: ScreenRect(x: -1512, y: 0, width: 1512, height: 982),
            isMain: false
        )
        let controller = makeController(screen, displays: [primaryViewer, builtIn], tender: TestDisplays.viewerID)
        await controller.refresh()

        controller.show(fold)

        XCTAssertEqual(screen.started.first?.frame, ScreenRect(x: -1448, y: 64, width: 1384, height: 854))
    }

    func testOnlyTenderDisplayLeavesPlacementToScrcpy() async {
        let screen = FakePhoneScreen(phones: [fold])
        let controller = makeController(screen, displays: [TestDisplays.viewer], tender: TestDisplays.viewerID)
        await controller.refresh()

        controller.show(fold)

        XCTAssertNil(screen.started.first?.frame)
    }

    func testMirroringBlocksShowing() async {
        let screen = FakePhoneScreen(phones: [fold])
        let controller = makeController(screen)
        controller.setMirroring(true)

        await controller.refresh()
        controller.show(fold)

        XCTAssertEqual(controller.state, .blockedByMirroring)
        XCTAssertTrue(screen.started.isEmpty)

        controller.setMirroring(false)
        XCTAssertEqual(controller.state, .ready([fold]))
    }

    func testSwitchingToMirrorStopsShowingScreen() async {
        let screen = FakePhoneScreen(phones: [fold])
        let controller = makeController(screen)
        await controller.refresh()
        controller.show(fold)

        controller.setMirroring(true)

        XCTAssertEqual(screen.stops, 1)
        XCTAssertEqual(controller.state, .blockedByMirroring)
    }

    func testEarlyExitShowsLastErrorLineUntilNextAttempt() async {
        let screen = FakePhoneScreen(phones: [fold])
        let controller = makeController(screen)
        await controller.refresh()
        controller.show(fold)

        screen.exit(PhoneScreenExit(runTime: 1.2, lastErrorLine: "ERROR: Device is unauthorized"))
        XCTAssertEqual(controller.problem, "ERROR: Device is unauthorized")
        XCTAssertEqual(controller.state, .ready([fold]))

        controller.show(fold)
        XCTAssertNil(controller.problem)
    }

    func testLateExitDoesNotReportError() async {
        let screen = FakePhoneScreen(phones: [fold])
        let controller = makeController(screen)
        await controller.refresh()
        controller.show(fold)

        screen.exit(PhoneScreenExit(runTime: 600, lastErrorLine: "INFO: Device disconnected"))

        XCTAssertNil(controller.problem)
    }

    func testShowIsIgnoredBeforeRefreshOrWhileShowing() async {
        let screen = FakePhoneScreen(phones: [fold])
        let controller = makeController(screen)

        controller.show(fold)
        await controller.refresh()
        controller.show(fold)
        controller.show(fold)

        XCTAssertEqual(screen.started.count, 1)
    }

    func testHideStopsScrcpy() async {
        let screen = FakePhoneScreen(phones: [fold])
        let controller = makeController(screen)
        await controller.refresh()
        controller.show(fold)

        controller.hide()

        XCTAssertEqual(screen.stops, 1)
        XCTAssertEqual(controller.state, .ready([fold]))
    }

    func testRefreshWhileShowingKeepsShowing() async {
        let screen = FakePhoneScreen(phones: [fold])
        let controller = makeController(screen)
        await controller.refresh()
        controller.show(fold)
        screen.phones = [fold, tablet]

        await controller.refresh()
        XCTAssertEqual(controller.state, .showing(fold))

        controller.hide()
        XCTAssertEqual(controller.state, .ready([fold, tablet]))
    }

    func testScrcpyExitingOnItsOwnReturnsToReady() async {
        let screen = FakePhoneScreen(phones: [fold])
        let controller = makeController(screen)
        var changes = 0
        controller.onChange = { changes += 1 }
        await controller.refresh()
        controller.show(fold)

        screen.exit()

        XCTAssertEqual(controller.state, .ready([fold]))
        XCTAssertEqual(changes, 3)
    }

    func testStartFailureIsReportedAndStateStaysReady() async {
        let screen = FakePhoneScreen(phones: [fold])
        screen.startFailure = FakeStartError()
        let controller = makeController(screen)
        await controller.refresh()

        controller.show(fold)

        XCTAssertEqual(controller.state, .ready([fold]))
        XCTAssertEqual(controller.problem, "scrcpy could not start: launch failed")
    }

    func testUninstallingScrcpyWhileShowingStopsIt() async {
        let screen = FakePhoneScreen(phones: [fold])
        let controller = makeController(screen)
        await controller.refresh()
        controller.show(fold)

        screen.availabilityResult = .scrcpyMissing
        await controller.refresh()

        XCTAssertEqual(screen.stops, 1)
        XCTAssertEqual(controller.state, .scrcpyMissing)
    }

    private func makeController(
        _ screen: FakePhoneScreen,
        displays: [DisplayArea] = [TestDisplays.main, TestDisplays.viewer],
        tender: DisplayID? = nil
    ) -> PhoneScreenController {
        PhoneScreenController(screen: screen, layout: FakeDisplayLayout(areas: displays)) { tender }
    }
}

private struct FakeStartError: LocalizedError {
    var errorDescription: String? { "launch failed" }
}

@MainActor
private final class FakePhoneScreen: PhoneScreenPort {
    var availabilityResult: PhoneScreenAvailability
    var phones: [AttachedPhone]
    var startFailure: Error?
    private(set) var started: [PhoneScreenWindow] = []
    private(set) var stops = 0
    private(set) var deviceQueries = 0
    private(set) var isRunning = false
    private var onExit: (@MainActor (PhoneScreenExit) -> Void)?

    init(availability: PhoneScreenAvailability = .available, phones: [AttachedPhone] = []) {
        availabilityResult = availability
        self.phones = phones
    }

    func availability() -> PhoneScreenAvailability {
        availabilityResult
    }

    func attachedPhones() async -> [AttachedPhone] {
        deviceQueries += 1
        return phones
    }

    func start(_ window: PhoneScreenWindow, onExit: @escaping @MainActor (PhoneScreenExit) -> Void) throws {
        if let startFailure {
            throw startFailure
        }
        started.append(window)
        isRunning = true
        self.onExit = onExit
    }

    func stop() {
        stops += 1
        isRunning = false
        onExit = nil
    }

    func exit(_ exit: PhoneScreenExit = PhoneScreenExit(runTime: 60, lastErrorLine: nil)) {
        isRunning = false
        onExit?(exit)
    }
}

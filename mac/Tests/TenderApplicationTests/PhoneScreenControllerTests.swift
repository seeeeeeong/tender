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

    func testShowWithoutMainDisplayLeavesPlacementToScrcpy() async {
        let screen = FakePhoneScreen(phones: [fold])
        let controller = PhoneScreenController(screen: screen, mainDisplay: FakeMainDisplay(nil))
        await controller.refresh()

        controller.show(fold)

        XCTAssertNil(screen.started.first?.frame)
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

    private func makeController(_ screen: FakePhoneScreen) -> PhoneScreenController {
        PhoneScreenController(screen: screen, mainDisplay: FakeMainDisplay())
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
    private var onExit: (@MainActor () -> Void)?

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

    func start(_ window: PhoneScreenWindow, onExit: @escaping @MainActor () -> Void) throws {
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

    func exit() {
        isRunning = false
        onExit?()
    }
}

import TenderApplication
import TenderDomain
import XCTest
@testable import TenderPresentation

final class PhoneScreenRowTests: XCTestCase {
    private let fold = AttachedPhone(serial: "R5CX10", model: "SM F971N")
    private let bare = AttachedPhone(serial: "emulator-5554")

    func testMissingScrcpyOffersInstallCommand() {
        let row = PhoneScreenRow(state: .scrcpyMissing)

        XCTAssertEqual(row.title, "scrcpy is not installed")
        XCTAssertEqual(row.action, .copy(command: "brew install scrcpy"))
        XCTAssertEqual(row.copyTitle, "Copy Command")
    }

    func testMissingAdbOffersPlatformTools() {
        let row = PhoneScreenRow(state: .adbMissing)

        XCTAssertEqual(row.title, "adb is not installed")
        XCTAssertEqual(row.action, .copy(command: "brew install --cask android-platform-tools"))
    }

    func testNoAttachedPhoneShowsUSBHint() {
        let row = PhoneScreenRow(state: .ready([]))

        XCTAssertEqual(row.title, "Show Phone Screen")
        XCTAssertEqual(row.detail, "Connect the phone over USB with USB debugging on")
        XCTAssertEqual(row.action, .unavailable)
    }

    func testMirroringDisablesRowWithReason() {
        let row = PhoneScreenRow(state: .blockedByMirroring)

        XCTAssertEqual(row.title, "Show Phone Screen")
        XCTAssertEqual(row.detail, "Unavailable while mirroring")
        XCTAssertEqual(row.action, .unavailable)
    }

    func testCheckingIsDisabledWithoutHint() {
        let row = PhoneScreenRow(state: .checking)

        XCTAssertEqual(row.action, .unavailable)
        XCTAssertNil(row.detail)
    }

    func testSinglePhoneShowsDirectly() {
        XCTAssertEqual(PhoneScreenRow(state: .ready([fold])).action, .show(fold))
    }

    func testSeveralPhonesOfferChoiceBySerial() {
        let row = PhoneScreenRow(state: .ready([fold, bare]))

        guard case let .choose(choices) = row.action else {
            return XCTFail("expected a choice")
        }
        XCTAssertEqual(choices.map(\.title), ["SM F971N (R5CX10)", "emulator-5554"])
        XCTAssertEqual(choices.map(\.id), ["R5CX10", "emulator-5554"])
    }

    func testShowingOffersHide() {
        let row = PhoneScreenRow(state: .showing(fold))

        XCTAssertEqual(row.title, "Hide Phone Screen")
        XCTAssertEqual(row.action, .hide)
        XCTAssertEqual(row.detail, "SM F971N (R5CX10)")
    }

    func testProblemReplacesDetail() {
        let row = PhoneScreenRow(state: .ready([fold]), problem: "scrcpy could not start: denied")

        XCTAssertEqual(row.detail, "scrcpy could not start: denied")
        XCTAssertEqual(row.action, .show(fold))
    }
}

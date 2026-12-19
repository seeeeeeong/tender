import Foundation
import TenderDomain
import XCTest
@testable import TenderAdapters

final class PhoneScreenToolTests: XCTestCase {
    func testParsesReadyDevicesWithModels() {
        let output = """
        * daemon not running; starting now at tcp:5037
        * daemon started successfully
        List of devices attached
        R5CX10ABC              device usb:1-1 product:q8q model:SM_F971N device:q8q transport_id:3
        emulator-5554          device product:sdk_gphone64 model:sdk_gphone64_arm64 transport_id:1
        R5CX99XYZ              unauthorized usb:1-2 transport_id:4
        192.168.0.5:5555       offline

        """

        XCTAssertEqual(AdbDevices.phones(from: output), [
            AttachedPhone(serial: "R5CX10ABC", model: "SM F971N"),
            AttachedPhone(serial: "emulator-5554", model: "sdk gphone64 arm64"),
        ])
    }

    func testParsesPlainDeviceListWithoutModel() {
        XCTAssertEqual(
            AdbDevices.phones(from: "List of devices attached\nR5CX10ABC\tdevice\n"),
            [AttachedPhone(serial: "R5CX10ABC")]
        )
        XCTAssertEqual(AdbDevices.phones(from: "List of devices attached\n\n"), [])
    }

    func testArgumentsPlaceTitledWindowInsideFrame() {
        let window = PhoneScreenWindow(
            serial: "R5CX10ABC",
            title: "Phone",
            frame: ScreenRect(x: 64, y: 64.4, width: 1384, height: 853.6)
        )

        XCTAssertEqual(ScrcpyArguments.arguments(for: window), [
            "--serial", "R5CX10ABC",
            "--window-title", "Phone",
            "--window-x", "64",
            "--window-y", "64",
            "--window-height", "854",
        ])
    }

    func testArgumentsWithoutFrameLeavePlacementToScrcpy() {
        let window = PhoneScreenWindow(serial: "R5CX10ABC", title: "Phone", frame: nil)

        XCTAssertEqual(ScrcpyArguments.arguments(for: window), ["--serial", "R5CX10ABC", "--window-title", "Phone"])
    }

    func testEnvironmentPointsScrcpyAtLocatedAdb() {
        let base = ["PATH": "/usr/bin", "ADB": "/old/adb"]

        XCTAssertEqual(
            ScrcpyArguments.environment(base, adb: "/opt/homebrew/bin/adb"),
            ["PATH": "/usr/bin", "ADB": "/opt/homebrew/bin/adb"]
        )
        XCTAssertEqual(ScrcpyArguments.environment(base, adb: nil), base)
    }

    func testLocatorPrefersCandidatesThenSearchPath() {
        let executables: Set = ["/usr/local/bin/scrcpy", "/custom/bin/scrcpy", "/other/scrcpy"]

        XCTAssertEqual(
            ToolLocator.locate(
                "scrcpy",
                preferring: ["/opt/homebrew/bin/scrcpy", "/usr/local/bin/scrcpy"],
                searchPath: "/custom/bin:/other",
                isExecutable: executables.contains
            ),
            "/usr/local/bin/scrcpy"
        )
        XCTAssertEqual(
            ToolLocator.locate("scrcpy", preferring: [], searchPath: "/missing:/other", isExecutable: executables.contains),
            "/other/scrcpy"
        )
        XCTAssertNil(ToolLocator.locate("scrcpy", preferring: [], searchPath: nil, isExecutable: executables.contains))
    }

    func testLastLineSkipsBlankAndTrailingLines() {
        XCTAssertEqual(
            LastLine.of("INFO: scrcpy 3.1\nERROR: Device is unauthorized\n  \n"),
            "ERROR: Device is unauthorized"
        )
        XCTAssertEqual(LastLine.of("partial line without newline"), "partial line without newline")
        XCTAssertNil(LastLine.of("\n \n"))
    }

    func testTimedProcessReturnsOutput() async {
        let output = await TimedProcess.output(of: "/bin/echo", arguments: ["List of devices attached"], timeout: 3)

        XCTAssertEqual(output, "List of devices attached\n")
    }

    func testTimedProcessKillsOnTimeout() async {
        let started = Date()

        let output = await TimedProcess.output(of: "/bin/sleep", arguments: ["10"], timeout: 0.2)

        XCTAssertNil(output)
        XCTAssertLessThan(Date().timeIntervalSince(started), 2)
    }

    func testTimedProcessMissingExecutableGivesNothing() async {
        let output = await TimedProcess.output(of: "/nonexistent/adb", arguments: [], timeout: 1)

        XCTAssertNil(output)
    }
}

import TenderDomain
import XCTest
@testable import TenderPresentation

final class HintTests: XCTestCase {
    func testChordUsesMacModifierOrder() {
        let chord = KeyChord(key: .right, modifiers: [.command, .shift, .option, .control])

        XCTAssertEqual(ChordText.text(for: chord), "⌃⌥⇧⌘→")
    }

    @MainActor
    func testShortcutHintMatchesWindowShuttleChords() {
        XCTAssertEqual(ShortcutHint.windowMoves.title, "Move a window to the phone")
        XCTAssertEqual(ShortcutHint.windowMoves.keys, "⌃⌥⌘→  ⌃⌥⌘←")
    }

    func testMissingPermissionOffersSettings() {
        let row = PermissionRow(kind: .screenRecording, isGranted: false)

        XCTAssertEqual(row.title, "Screen Recording")
        XCTAssertEqual(row.actionTitle, "Open Settings")
    }

    func testGrantedPermissionHasNoAction() {
        let row = PermissionRow(kind: .accessibility, isGranted: true)

        XCTAssertEqual(row.detail, "Allowed")
        XCTAssertNil(row.actionTitle)
    }

    func testPermissionNoticeIsHiddenWhenEverythingIsAllowed() {
        let notice = PermissionNotice(rows: [
            PermissionRow(kind: .screenRecording, isGranted: true),
            PermissionRow(kind: .accessibility, isGranted: true),
        ])

        XCTAssertFalse(notice.isVisible)
        XCTAssertEqual(notice.missing, [])
    }

    func testPermissionNoticeListsOnlyMissingPermissions() {
        let notice = PermissionNotice(rows: [
            PermissionRow(kind: .screenRecording, isGranted: true),
            PermissionRow(kind: .accessibility, isGranted: false),
        ])

        XCTAssertTrue(notice.isVisible)
        XCTAssertEqual(notice.missing.map(\.kind), [.accessibility])
    }
}

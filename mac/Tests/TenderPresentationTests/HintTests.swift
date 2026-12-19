import TenderDomain
import XCTest
@testable import TenderPresentation

final class HintTests: XCTestCase {
    func testChordUsesMacModifierOrder() {
        let chord = KeyChord(key: .right, modifiers: [.command, .shift, .option, .control])

        XCTAssertEqual(ChordText.text(for: chord), "⌃⌥⇧⌘→")
    }

    @MainActor
    func testShortcutHintsMatchWindowShuttleChords() {
        XCTAssertEqual(ShortcutHint.all.map(\.keys), ["⌃⌥⌘→", "⌃⌥⌘←"])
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
}

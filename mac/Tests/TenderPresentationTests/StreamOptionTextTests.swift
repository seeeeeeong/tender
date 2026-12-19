import TenderDomain
import XCTest
@testable import TenderPresentation

final class StreamOptionTextTests: XCTestCase {
    func testModeTitles() {
        XCTAssertEqual(StreamMode.allCases.map(StreamOptionText.title(for:)), ["Extend", "Mirror"])
    }

    func testTextSizeTitlesFromLargestText() {
        XCTAssertEqual(TextSize.allCases.map(StreamOptionText.title(for:)), ["Larger text", "Default", "More space"])
    }

    func testModeDetails() {
        XCTAssertEqual(StreamOptionText.detail(for: .mirror), "The phone shows the Mac's main display.")
        XCTAssertEqual(StreamOptionText.detail(for: .extend), "The phone is a separate display next to the Mac's.")
    }

    @MainActor
    func testWindowShortcutsAreHiddenWhileMirroring() {
        XCTAssertEqual(ShortcutHint.hints(for: .extend), ShortcutHint.all)
        XCTAssertEqual(ShortcutHint.hints(for: .mirror), [])
    }
}

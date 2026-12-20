import TenderDomain
import XCTest
@testable import TenderPresentation

final class StreamOptionTextTests: XCTestCase {
    func testModeTitles() {
        XCTAssertEqual(StreamMode.allCases.map(StreamOptionText.title(for:)), ["Extend", "Mirror"])
    }

    func testModeSubtitles() {
        XCTAssertEqual(StreamMode.allCases.map(StreamOptionText.subtitle(for:)), ["A second display", "Show this Mac"])
    }

    func testTextSizeTitlesFromLargestText() {
        XCTAssertEqual(TextSize.allCases.map(StreamOptionText.title(for:)), ["Larger text", "Default", "More space"])
    }

    func testTextSizeGlyphsShrinkTowardMoreSpace() {
        XCTAssertEqual(TextSize.allCases.map(StreamOptionText.glyphScale(for:)), [1.2, 1, 0.8])
    }

    @MainActor
    func testExtendShowsTextSizeAndShortcutHint() {
        let options = DisplayOptions(preferences: StreamPreferences(mode: .extend, textSize: .moreSpace))

        XCTAssertEqual(options.tiles.map(\.mode), [.extend, .mirror])
        XCTAssertEqual(options.tiles.map(\.isSelected), [true, false])
        XCTAssertTrue(options.showsTextSize)
        XCTAssertEqual(options.textSizes.filter(\.isSelected).map(\.textSize), [.moreSpace])
        XCTAssertEqual(options.shortcutHint, ShortcutHint.windowMoves)
    }

    @MainActor
    func testMirrorHidesTextSizeAndShortcutHint() {
        let options = DisplayOptions(preferences: StreamPreferences(mode: .mirror, textSize: .standard))

        XCTAssertEqual(options.tiles.map(\.isSelected), [false, true])
        XCTAssertFalse(options.showsTextSize)
        XCTAssertNil(options.shortcutHint)
    }
}

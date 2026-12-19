import XCTest
@testable import TenderAdapters

final class UnicodeChunksTests: XCTestCase {
    func testShortTextIsOneChunk() {
        XCTAssertEqual(UnicodeChunks.split("한abc"), [Array("한abc".utf16)])
    }

    func testEmptyTextHasNoChunks() {
        XCTAssertEqual(UnicodeChunks.split(""), [])
    }

    func testSplitsAtLimit() {
        let chunks = UnicodeChunks.split(String(repeating: "a", count: 45))

        XCTAssertEqual(chunks.map(\.count), [20, 20, 5])
    }

    func testNeverSplitsSurrogatePairs() {
        let chunks = UnicodeChunks.split("ab😀", maxUTF16Length: 3)

        XCTAssertEqual(chunks, [Array("ab".utf16), Array("😀".utf16)])
    }
}

import Foundation
import XCTest
@testable import TenderAdapters

final class AnnexBFormatterTests: XCTestCase {
    func testReplacesLengthPrefixesWithStartCodes() throws {
        let units = Data([0, 0, 0, 2, 0x65, 0xAA, 0, 0, 0, 1, 0x41])

        let output = try AnnexBFormatter.format(lengthPrefixed: units, parameterSets: [])

        XCTAssertEqual(output, Data([0, 0, 0, 1, 0x65, 0xAA, 0, 0, 0, 1, 0x41]))
    }

    func testPrependsParameterSetsBeforeUnits() throws {
        let sps = Data([0x67, 0x01])
        let pps = Data([0x68, 0x02])
        let units = Data([0, 0, 0, 1, 0x65])

        let output = try AnnexBFormatter.format(lengthPrefixed: units, parameterSets: [sps, pps])

        XCTAssertEqual(output, Data([0, 0, 0, 1, 0x67, 0x01, 0, 0, 0, 1, 0x68, 0x02, 0, 0, 0, 1, 0x65]))
    }

    func testRejectsUnitLongerThanBuffer() {
        let units = Data([0, 0, 0, 5, 0x65])

        XCTAssertThrowsError(try AnnexBFormatter.format(lengthPrefixed: units, parameterSets: [])) { error in
            XCTAssertEqual(error as? AnnexBFormatterError, .truncatedUnit(offset: 0, declaredLength: 5))
        }
    }

    func testRejectsTruncatedLengthPrefix() {
        let units = Data([0, 0, 0, 1, 0x65, 0, 0])

        XCTAssertThrowsError(try AnnexBFormatter.format(lengthPrefixed: units, parameterSets: [])) { error in
            XCTAssertEqual(error as? AnnexBFormatterError, .truncatedLengthPrefix(offset: 5))
        }
    }
}

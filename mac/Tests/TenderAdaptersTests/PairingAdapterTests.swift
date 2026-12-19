import CoreImage
import Foundation
import TenderDomain
import XCTest
@testable import TenderAdapters

final class AddressTextTests: XCTestCase {
    func testFormatsIPv4() {
        XCTAssertEqual(AddressText.host(from: Data([192, 168, 0, 10])), "192.168.0.10")
    }

    func testFormatsCompressedIPv6() {
        let bytes = Data([0xFD, 0x7A, 0x11, 0x5C, 0xA1, 0xE0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1])

        XCTAssertEqual(AddressText.host(from: bytes), "fd7a:115c:a1e0::1")
    }

    func testRejectsOtherLengths() {
        XCTAssertNil(AddressText.host(from: Data([1, 2, 3])))
    }
}

final class BonjourRecordTests: XCTestCase {
    func testReadsTheDeviceID() {
        let phone = BonjourRecord.phone(serviceName: "Fold", domain: "local.", id: "b0b1b2b3b4b5b6b7b8b9babbbcbdbebf")

        XCTAssertEqual(phone?.id.hex, "b0b1b2b3b4b5b6b7b8b9babbbcbdbebf")
        XCTAssertEqual(phone?.route, .service(name: "Fold", domain: "local."))
    }

    func testIgnoresServicesWithoutAValidID() {
        XCTAssertNil(BonjourRecord.phone(serviceName: "Fold", domain: "local.", id: nil))
        XCTAssertNil(BonjourRecord.phone(serviceName: "Fold", domain: "local.", id: "xyz"))
    }
}

final class QRCodeTests: XCTestCase {
    private let uri = "tender://pair?v=2&mac=a0a1a2a3a4a5a6a7a8a9aaabacadaeaf&key=AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8&name=Lee%27s%20Mac"

    func testRenderedImageScansBackToTheURI() throws {
        let code = try XCTUnwrap(QRCode(encoding: uri))
        let image = try XCTUnwrap(code.image(pixelsPerModule: 8))
        let detector = try XCTUnwrap(CIDetector(ofType: CIDetectorTypeQRCode, context: nil, options: nil))

        let messages = detector.features(in: CIImage(cgImage: image)).compactMap { ($0 as? CIQRCodeFeature)?.messageString }

        XCTAssertEqual(messages, [uri])
        XCTAssertEqual(image.width, (code.size + 2 * QRCode.quietZone) * 8)
    }

    func testFinderPatternsAreNotMirrored() throws {
        let code = try XCTUnwrap(QRCode(encoding: uri))
        let margin = (0..<code.size).first { code.isDark(x: $0, y: $0) } ?? 0
        let far = code.size - margin - 7

        XCTAssertTrue(isFinder(code, x: margin, y: margin))
        XCTAssertTrue(isFinder(code, x: far, y: margin))
        XCTAssertTrue(isFinder(code, x: margin, y: far))
        XCTAssertFalse(isFinder(code, x: far, y: far))
    }

    func testTerminalLinesUseTwoRowsPerLine() throws {
        let code = try XCTUnwrap(QRCode(encoding: uri))
        let side = code.size + 2 * QRCode.quietZone

        let lines = code.terminalLines()

        XCTAssertEqual(lines.count, (side + 1) / 2)
        XCTAssertTrue(lines.allSatisfy { $0.count == side })
        XCTAssertEqual(lines.first, String(repeating: "█", count: side))
    }

    func testSmallMatrixRendering() {
        let code = QRCode(size: 2, modules: [true, false, false, true])

        let lines = code.terminalLines()

        XCTAssertEqual(lines[2], "████▄▀████")
    }

    private func isFinder(_ code: QRCode, x: Int, y: Int) -> Bool {
        (0..<7).allSatisfy { row in
            (0..<7).allSatisfy { column in
                let ring = min(row, column, 6 - row, 6 - column)
                return code.isDark(x: x + column, y: y + row) == (ring != 1)
            }
        }
    }
}

final class KeychainStoreTests: XCTestCase {
    private let service = "dev.seeeeeeong.tender.tests.\(UUID().uuidString)"

    override func tearDown() {
        try? KeychainPairingStore(service: service).removeAll()
        try? KeychainMacIdentityStore(service: service).remove()
    }

    func testPairedPhonesRoundTrip() throws {
        let store = KeychainPairingStore(service: service)
        let phone = PairedPhone(
            id: DeviceID(bytes: Data(repeating: 0xB0, count: 16))!,
            key: PairingKey(bytes: Data(repeating: 7, count: 32))!,
            name: "Fold",
            addresses: [ViewerEndpoint(host: "100.64.0.2")],
            lastConnected: Date(timeIntervalSince1970: 1_000)
        )

        XCTAssertEqual(try store.load(), [])
        try store.save([phone])
        try store.save([phone])

        XCTAssertEqual(try KeychainPairingStore(service: service).load(), [phone])
    }

    func testMacIdentityRoundTrip() throws {
        let store = KeychainMacIdentityStore(service: service)
        let id = DeviceID(bytes: Data(repeating: 0xA0, count: 16))!

        XCTAssertNil(try store.load())
        try store.save(id)

        XCTAssertEqual(try KeychainMacIdentityStore(service: service).load(), id)
    }
}

final class SecureRandomTests: XCTestCase {
    func testProducesTheRequestedLengthAndDiffers() {
        let random = SecureRandom()

        XCTAssertEqual(random.bytes(count: 32).count, 32)
        XCTAssertNotEqual(random.bytes(count: 32), random.bytes(count: 32))
    }
}

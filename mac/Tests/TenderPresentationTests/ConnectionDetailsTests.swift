import Foundation
import TenderApplication
import TenderDomain
import XCTest
@testable import TenderPresentation

final class ConnectionDetailsTests: XCTestCase {
    private let fold = ConnectedPhone(
        id: DeviceID(bytes: Data(repeating: 0xB0, count: 16))!,
        name: "Fold",
        route: .address(ViewerEndpoint(host: "172.20.10.1"))
    )
    private let stream = PixelSize(width: 2448, height: 1848)

    func testNoDetailsWhileNotStreaming() {
        XCTAssertEqual(ConnectionDetails(state: .idle).rows, [])
        XCTAssertEqual(ConnectionDetails(state: .connecting(.pairedPhones)).rows, [])
    }

    func testStreamingDetailsCarryRouteSizeAndBothLatencies() {
        let latency = LatencySummary(renderedFrames: 300, droppedFrames: 0, median: 0.0264, percentile95: 0.0351, maximum: 0.06)

        let details = ConnectionDetails(state: .streaming(fold, stream: stream, latency: latency))

        XCTAssertEqual(details.rows.map(\.label), ["Route", "Stream", "Latency median", "Latency p95"])
        XCTAssertEqual(details.rows.map(\.value), ["172.20.10.1", "2448 x 1848", "26 ms", "35 ms"])
    }

    func testLatencyIsMeasuredUntilFramesRender() {
        let empty = LatencySummary(renderedFrames: 0, droppedFrames: 0, median: 0, percentile95: 0, maximum: 0)

        let details = ConnectionDetails(state: .streaming(fold, stream: stream, latency: empty))

        XCTAssertEqual(details.rows.suffix(2).map(\.value), ["Measuring", "Measuring"])
    }
}

import Foundation
import TenderApplication
import TenderDomain

@MainActor
final class PrintingSessionObserver: SessionObserverPort {
    private let pairing: PairingService
    private let phone: DeviceID

    init(pairing: PairingService, phone: DeviceID) {
        self.pairing = pairing
        self.phone = phone
    }

    func streamStarted(_ geometry: DisplayGeometry) {
        print("streaming \(geometry.widthPixels)x\(geometry.heightPixels)")
        fflush(stdout)
    }

    func latencyMeasured(_ summary: LatencySummary) {
        print(String(
            format: "latency median=%.0fms p95=%.0fms max=%.0fms rendered=%d dropped=%d",
            summary.median * 1000,
            summary.percentile95 * 1000,
            summary.maximum * 1000,
            summary.renderedFrames,
            summary.droppedFrames
        ))
        fflush(stdout)
    }

    func phoneNamed(_ name: String) {
        pairing.rename(phone, to: name)
        print("phone name \(name)")
        fflush(stdout)
    }

    func addressesReported(_ addresses: [ViewerEndpoint]) {
        pairing.update(phone, addresses: addresses)
        print("phone addresses \(addresses.map { "\($0.host):\($0.port)" }.joined(separator: " "))")
        fflush(stdout)
    }
}

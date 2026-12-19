import Foundation
import TenderDomain

@MainActor
final class PrintingSessionObserver: SessionObserverPort {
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
}

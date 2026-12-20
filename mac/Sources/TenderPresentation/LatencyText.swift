import Foundation
import TenderDomain

public enum LatencyText {
    public static func median(of summary: LatencySummary?) -> String? {
        measured(summary).map { milliseconds($0.median) }
    }

    public static func percentile95(of summary: LatencySummary?) -> String? {
        measured(summary).map { milliseconds($0.percentile95) }
    }

    private static func measured(_ summary: LatencySummary?) -> LatencySummary? {
        guard let summary, summary.renderedFrames > 0 else {
            return nil
        }
        return summary
    }

    private static func milliseconds(_ interval: TimeInterval) -> String {
        "\(Int((interval * 1000).rounded())) ms"
    }
}

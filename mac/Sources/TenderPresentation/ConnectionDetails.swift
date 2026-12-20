import TenderApplication
import TenderDomain

public struct ConnectionDetails: Equatable {
    public struct Row: Equatable, Identifiable {
        public let label: String
        public let value: String

        public var id: String { label }
    }

    private static let measuring = "Measuring"

    public let rows: [Row]

    public init(state: ConnectionState) {
        guard case let .streaming(phone, stream, latency) = state else {
            rows = []
            return
        }
        rows = [
            Row(label: "Route", value: RouteText.text(for: phone.route)),
            Row(label: "Stream", value: "\(stream.width) x \(stream.height)"),
            Row(label: "Latency median", value: LatencyText.median(of: latency) ?? Self.measuring),
            Row(label: "Latency p95", value: LatencyText.percentile95(of: latency) ?? Self.measuring),
        ]
    }
}

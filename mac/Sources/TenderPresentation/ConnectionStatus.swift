import Foundation
import TenderApplication
import TenderDomain

public struct ConnectionStatus: Equatable {
    public enum Symbol: String {
        case idle = "rectangle.on.rectangle"
        case connecting = "rectangle.on.rectangle.angled"
        case streaming = "rectangle.fill.on.rectangle.fill"
        case failed = "exclamationmark.triangle"
    }

    public let title: String
    public let details: [String]
    public let symbol: Symbol
    public let isActive: Bool

    public init(state: ConnectionState, now: Date) {
        switch state {
        case .idle:
            title = "Not connected"
            details = []
            symbol = .idle
            isActive = false
        case let .connecting(target):
            title = Self.searching(for: target)
            details = []
            symbol = .connecting
            isActive = true
        case let .streaming(phone, stream, latency):
            title = "Streaming to \(phone.name)"
            details = [RouteText.text(for: phone.route), Self.size(of: stream), Self.latency(latency)]
            symbol = .streaming
            isActive = true
        case let .failed(target, reason, retryAt):
            title = Self.waiting(for: target)
            details = [reason, Self.retry(at: retryAt, now: now)]
            symbol = .failed
            isActive = true
        }
    }

    private static func searching(for target: ConnectionTarget) -> String {
        switch target {
        case .pairedPhones:
            return "Looking for your phone"
        case let .host(endpoint):
            return "Connecting to \(EndpointText.text(for: endpoint))"
        }
    }

    private static func waiting(for target: ConnectionTarget) -> String {
        switch target {
        case .pairedPhones:
            return "Waiting for your phone"
        case let .host(endpoint):
            return "Waiting for \(EndpointText.text(for: endpoint))"
        }
    }

    private static func size(of stream: DisplayGeometry) -> String {
        "\(stream.widthPixels) x \(stream.heightPixels) pixels"
    }

    private static func latency(_ summary: LatencySummary?) -> String {
        guard let summary, summary.renderedFrames > 0 else {
            return "Measuring latency"
        }
        return "Latency \(milliseconds(summary.median)) median, \(milliseconds(summary.percentile95)) p95"
    }

    private static func milliseconds(_ interval: TimeInterval) -> String {
        "\(Int((interval * 1000).rounded())) ms"
    }

    private static func retry(at date: Date, now: Date) -> String {
        let seconds = Int(date.timeIntervalSince(now).rounded(.up))
        guard seconds > 0 else {
            return "Retrying now"
        }
        return "Retrying in \(seconds) s"
    }
}

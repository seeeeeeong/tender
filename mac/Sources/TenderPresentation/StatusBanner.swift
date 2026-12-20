import Foundation
import TenderApplication
import TenderDomain

public struct StatusBanner: Equatable {
    public enum Action: Equatable {
        case connect
        case disconnect
        case stop
        case pair

        public var title: String {
            switch self {
            case .connect: "Connect"
            case .disconnect: "Disconnect"
            case .stop: "Stop"
            case .pair: "Pair a Phone…"
            }
        }
    }

    public let tone: ConnectionTone
    public let title: String
    public let subtitle: String?
    public let action: Action

    public init(state: ConnectionState, hasPairedPhones: Bool, now: Date) {
        tone = ConnectionTone(state: state)
        switch state {
        case .idle:
            title = "Not connected"
            subtitle = hasPairedPhones ? nil : "No paired phones yet"
            action = hasPairedPhones ? .connect : .pair
        case let .connecting(target):
            title = Self.searching(for: target)
            subtitle = Self.searchScope(for: target)
            action = .stop
        case let .streaming(phone, _, latency):
            title = phone.name
            subtitle = Self.streaming(latency)
            action = .disconnect
        case let .failed(target, reason, retryAt):
            title = Self.waiting(for: target)
            subtitle = "\(reason) · \(Self.retry(at: retryAt, now: now))"
            action = .stop
        }
    }

    private static func searching(for target: ConnectionTarget) -> String {
        switch target {
        case .pairedPhones:
            "Looking for your phone…"
        case let .host(endpoint):
            "Connecting to \(EndpointText.text(for: endpoint))…"
        }
    }

    private static func searchScope(for target: ConnectionTarget) -> String? {
        switch target {
        case .pairedPhones:
            "Wi-Fi, hotspot or USB"
        case .host:
            nil
        }
    }

    private static func waiting(for target: ConnectionTarget) -> String {
        switch target {
        case .pairedPhones:
            "Waiting for your phone"
        case let .host(endpoint):
            "Waiting for \(EndpointText.text(for: endpoint))"
        }
    }

    private static func streaming(_ latency: LatencySummary?) -> String {
        guard let latency = LatencyText.median(of: latency) else {
            return "Streaming"
        }
        return "Streaming · \(latency)"
    }

    private static func retry(at date: Date, now: Date) -> String {
        let seconds = Int(date.timeIntervalSince(now).rounded(.up))
        guard seconds > 0 else {
            return "Retrying now"
        }
        return "Retrying in \(seconds) s"
    }
}

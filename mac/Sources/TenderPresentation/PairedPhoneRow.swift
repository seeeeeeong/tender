import Foundation
import TenderApplication
import TenderDomain

public struct PairedPhoneRow: Equatable, Identifiable {
    public let id: DeviceID
    public let name: String
    public let detail: String
    public let isStreaming: Bool
    public let offersConnect: Bool

    public init(phone: PairedPhone, state: ConnectionState, now: Date) {
        id = phone.id
        name = phone.name
        offersConnect = Self.isSettled(state)
        if case let .streaming(connected, _, _) = state, connected.id == phone.id {
            isStreaming = true
            detail = "Streaming"
        } else {
            isStreaming = false
            detail = phone.lastConnected.map { "Last connected \(Self.elapsed(since: $0, now: now))" } ?? "Never connected"
        }
    }

    public static func rows(for phones: [PairedPhone], state: ConnectionState, now: Date) -> [PairedPhoneRow] {
        phones
            .sorted { ($0.lastConnected ?? .distantPast) > ($1.lastConnected ?? .distantPast) }
            .map { PairedPhoneRow(phone: $0, state: state, now: now) }
    }

    private static func isSettled(_ state: ConnectionState) -> Bool {
        switch state {
        case .idle, .failed: true
        case .connecting, .streaming: false
        }
    }

    private static func elapsed(since date: Date, now: Date) -> String {
        let seconds = Int(now.timeIntervalSince(date))
        switch seconds {
        case ..<60:
            return "just now"
        case ..<3_600:
            return "\(seconds / 60) min ago"
        case ..<86_400:
            return "\(seconds / 3_600) h ago"
        default:
            return "\(seconds / 86_400) d ago"
        }
    }
}

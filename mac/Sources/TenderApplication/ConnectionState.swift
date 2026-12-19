import Foundation
import TenderDomain

public enum ConnectionState: Equatable, Sendable {
    case idle
    case connecting(ViewerEndpoint)
    case streaming(ViewerEndpoint, stream: DisplayGeometry, latency: LatencySummary?)
    case failed(ViewerEndpoint, reason: String, retryAt: Date)

    public var endpoint: ViewerEndpoint? {
        switch self {
        case .idle:
            return nil
        case let .connecting(endpoint), let .streaming(endpoint, _, _), let .failed(endpoint, _, _):
            return endpoint
        }
    }
}

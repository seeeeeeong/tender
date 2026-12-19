import Foundation
import TenderDomain

public struct ConnectedPhone: Equatable, Sendable {
    public let id: DeviceID
    public var name: String
    public let route: PhoneRoute

    public init(id: DeviceID, name: String, route: PhoneRoute) {
        self.id = id
        self.name = name
        self.route = route
    }
}

public enum ConnectionState: Equatable, Sendable {
    case idle
    case connecting(ConnectionTarget)
    case streaming(ConnectedPhone, stream: DisplayGeometry, latency: LatencySummary?)
    case failed(ConnectionTarget, reason: String, retryAt: Date)
}

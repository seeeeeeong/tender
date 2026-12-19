public struct ViewerEndpoint: Hashable, Codable, Sendable {
    public static let defaultPort: UInt16 = 7420

    public let host: String
    public let port: UInt16

    public init(host: String, port: UInt16 = ViewerEndpoint.defaultPort) {
        self.host = host
        self.port = port
    }
}

public struct RecentEndpoints: Equatable, Sendable {
    public static let capacity = 5

    public private(set) var endpoints: [ViewerEndpoint]

    public init(_ endpoints: [ViewerEndpoint] = []) {
        self.endpoints = Array(endpoints.prefix(Self.capacity))
    }

    public mutating func remember(_ endpoint: ViewerEndpoint) {
        endpoints.removeAll { $0 == endpoint }
        endpoints.insert(endpoint, at: 0)
        endpoints = Array(endpoints.prefix(Self.capacity))
    }
}

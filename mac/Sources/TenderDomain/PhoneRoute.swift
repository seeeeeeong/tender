public enum PhoneRoute: Hashable, Sendable {
    case address(ViewerEndpoint)
    case service(name: String, domain: String)

    public static let usb = PhoneRoute.address(ViewerEndpoint(host: "127.0.0.1"))
}

public struct NearbyPhone: Equatable, Sendable {
    public let id: DeviceID
    public let route: PhoneRoute

    public init(id: DeviceID, route: PhoneRoute) {
        self.id = id
        self.route = route
    }
}

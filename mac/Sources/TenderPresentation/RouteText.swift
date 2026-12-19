import TenderDomain

public enum RouteText {
    public static func text(for route: PhoneRoute) -> String {
        switch route {
        case .usb:
            return "Over USB"
        case let .address(endpoint):
            return "Over \(EndpointText.text(for: endpoint))"
        case .service:
            return "Over the local network"
        }
    }
}

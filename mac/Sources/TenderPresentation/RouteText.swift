import TenderDomain

public enum RouteText {
    public static func text(for route: PhoneRoute) -> String {
        switch route {
        case .usb:
            return "USB"
        case let .address(endpoint):
            return EndpointText.text(for: endpoint)
        case .service:
            return "Local network"
        }
    }
}

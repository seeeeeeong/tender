import TenderDomain

public enum CandidateRoutes {
    public static func routes(toPaired phones: [PairedPhone], nearby: [NearbyPhone], gateway: String?) -> [PhoneRoute] {
        let ordered = phones.sorted { ($0.lastConnected ?? .distantPast) > ($1.lastConnected ?? .distantPast) }
        let bonjour = ordered.flatMap { phone in nearby.filter { $0.id == phone.id }.map(\.route) }
        let reported = ordered.flatMap(\.addresses).map(PhoneRoute.address)
        return unique(bonjour + gatewayRoute(gateway) + reported + [.usb])
    }

    public static func routesForPairing(excluding phones: [PairedPhone], nearby: [NearbyPhone], gateway: String?) -> [PhoneRoute] {
        let paired = Set(phones.map(\.id))
        let unpaired = nearby.filter { !paired.contains($0.id) }.map(\.route)
        return unique(unpaired + gatewayRoute(gateway) + [.usb])
    }

    private static func gatewayRoute(_ gateway: String?) -> [PhoneRoute] {
        gateway.map { [.address(ViewerEndpoint(host: $0))] } ?? []
    }

    private static func unique(_ routes: [PhoneRoute]) -> [PhoneRoute] {
        var seen = Set<PhoneRoute>()
        return routes.filter { seen.insert($0).inserted }
    }
}

import Foundation
import SystemConfiguration
import TenderDomain

public final class SystemGateway: GatewayPort {
    private static let globalIPv4Key = "State:/Network/Global/IPv4" as CFString

    public init() {}

    public func defaultGateway() -> String? {
        guard let store = SCDynamicStoreCreate(nil, "tender" as CFString, nil, nil),
              let state = SCDynamicStoreCopyValue(store, Self.globalIPv4Key) as? [String: Any] else {
            return nil
        }
        return state["Router"] as? String
    }
}

import Foundation
import TenderDomain

public final class UserDefaultsEndpointStore: EndpointStorePort {
    public static let defaultKey = "recentEndpoints"

    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, key: String = UserDefaultsEndpointStore.defaultKey) {
        self.defaults = defaults
        self.key = key
    }

    public func load() -> [ViewerEndpoint] {
        guard let data = defaults.data(forKey: key) else {
            return []
        }
        return (try? JSONDecoder().decode([ViewerEndpoint].self, from: data)) ?? []
    }

    public func save(_ endpoints: [ViewerEndpoint]) {
        guard let data = try? JSONEncoder().encode(endpoints) else {
            return
        }
        defaults.set(data, forKey: key)
    }
}

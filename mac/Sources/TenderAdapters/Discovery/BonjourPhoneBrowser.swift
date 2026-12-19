import Foundation
import Network
import TenderDomain

public final class BonjourPhoneBrowser: NearbyPhonesPort, @unchecked Sendable {
    public static let serviceType = "_tender._tcp"

    private let browser: NWBrowser
    private let queue = DispatchQueue(label: "tender.bonjour")
    private let lock = NSLock()
    private var phones: [NearbyPhone] = []

    public init() {
        browser = NWBrowser(for: .bonjourWithTXTRecord(type: Self.serviceType, domain: nil), using: NWParameters())
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            self?.update(results)
        }
        browser.start(queue: queue)
    }

    deinit {
        browser.cancel()
    }

    public func nearbyPhones() -> [NearbyPhone] {
        lock.withLock { phones }
    }

    private func update(_ results: Set<NWBrowser.Result>) {
        let found = results
            .compactMap { result -> NearbyPhone? in
                guard case let .service(name, _, domain, _) = result.endpoint,
                      case let .bonjour(record) = result.metadata else {
                    return nil
                }
                return BonjourRecord.phone(serviceName: name, domain: domain, id: record["id"])
            }
            .sorted { $0.id.hex < $1.id.hex }
        lock.withLock { phones = found }
    }
}

enum BonjourRecord {
    static func phone(serviceName: String, domain: String, id: String?) -> NearbyPhone? {
        guard let id = id.flatMap(DeviceID.init(hex:)) else {
            return nil
        }
        return NearbyPhone(id: id, route: .service(name: serviceName, domain: domain))
    }
}

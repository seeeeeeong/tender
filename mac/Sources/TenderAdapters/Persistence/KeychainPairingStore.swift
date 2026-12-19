import Foundation
import TenderDomain

public final class KeychainPairingStore: PairingStorePort {
    public static let defaultService = "dev.seeeeeeong.tender"

    private let item: KeychainItem

    public init(service: String = KeychainPairingStore.defaultService) {
        item = KeychainItem(service: service, account: "paired-phones")
    }

    public func load() throws -> [PairedPhone] {
        guard let data = try item.read() else {
            return []
        }
        return try JSONDecoder().decode([PairedPhone].self, from: data)
    }

    public func save(_ phones: [PairedPhone]) throws {
        try item.write(JSONEncoder().encode(phones))
    }

    public func removeAll() throws {
        try item.delete()
    }
}

public final class KeychainMacIdentityStore: MacIdentityStorePort {
    private let item: KeychainItem

    public init(service: String = KeychainPairingStore.defaultService) {
        item = KeychainItem(service: service, account: "mac-id")
    }

    public func load() throws -> DeviceID? {
        try item.read().flatMap { String(data: $0, encoding: .utf8) }.flatMap(DeviceID.init(hex:))
    }

    public func save(_ id: DeviceID) throws {
        try item.write(Data(id.hex.utf8))
    }

    public func remove() throws {
        try item.delete()
    }
}

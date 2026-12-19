import Foundation
import TenderDomain
@testable import TenderApplication

enum TestPhones {
    static let macID = DeviceID(bytes: Data(repeating: 0xA0, count: 16))!
    static let fold = PairedPhone(
        id: DeviceID(bytes: Data(repeating: 0xB0, count: 16))!,
        key: PairingKey(bytes: Data(repeating: 0x01, count: 32))!,
        name: "Fold"
    )
    static let tablet = PairedPhone(
        id: DeviceID(bytes: Data(repeating: 0xC0, count: 16))!,
        key: PairingKey(bytes: Data(repeating: 0x02, count: 32))!,
        name: "Tablet"
    )
    static let newcomer = DeviceID(bytes: Data(repeating: 0xD0, count: 16))!
}

final class InMemoryPairingStore: PairingStorePort {
    var phones: [PairedPhone]
    var failure: Error?
    private(set) var saves = 0

    init(_ phones: [PairedPhone] = []) {
        self.phones = phones
    }

    func load() throws -> [PairedPhone] {
        if let failure {
            throw failure
        }
        return phones
    }

    func save(_ phones: [PairedPhone]) throws {
        if let failure {
            throw failure
        }
        self.phones = phones
        saves += 1
    }
}

final class InMemoryIdentityStore: MacIdentityStorePort {
    var id: DeviceID?
    var failure: Error?

    init(_ id: DeviceID? = TestPhones.macID) {
        self.id = id
    }

    func load() throws -> DeviceID? {
        if let failure {
            throw failure
        }
        return id
    }

    func save(_ id: DeviceID) throws {
        self.id = id
    }
}

final class CountingRandom: RandomPort, @unchecked Sendable {
    private let lock = NSLock()
    private var next: UInt8 = 0x40

    func bytes(count: Int) -> Data {
        lock.withLock {
            defer { next &+= 1 }
            return Data(repeating: next, count: count)
        }
    }

    static func key(filledWith byte: UInt8) -> PairingKey {
        PairingKey(bytes: Data(repeating: byte, count: PairingKey.length))!
    }
}

final class FakeNearbyPhones: NearbyPhonesPort, @unchecked Sendable {
    var phones: [NearbyPhone]

    init(_ phones: [NearbyPhone] = []) {
        self.phones = phones
    }

    func nearbyPhones() -> [NearbyPhone] {
        phones
    }
}

final class FakeGateway: GatewayPort, @unchecked Sendable {
    var gateway: String?

    init(_ gateway: String? = nil) {
        self.gateway = gateway
    }

    func defaultGateway() -> String? {
        gateway
    }
}

@MainActor
func makePairing(
    store: InMemoryPairingStore = InMemoryPairingStore([TestPhones.fold]),
    identity: InMemoryIdentityStore = InMemoryIdentityStore(),
    random: CountingRandom = CountingRandom()
) -> PairingService {
    PairingService(store: store, identity: identity, random: random, macName: "Lee's Mac")
}

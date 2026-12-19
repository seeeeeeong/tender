import Foundation
import TenderDomain

@MainActor
public final class PairingService {
    public private(set) var phones: [PairedPhone] {
        didSet {
            if phones != oldValue {
                persist()
                onChange?()
            }
        }
    }

    public private(set) var invitation: PairingInvitation? {
        didSet {
            if invitation != oldValue {
                onChange?()
            }
        }
    }

    public private(set) var newlyPaired: DeviceID? {
        didSet {
            if newlyPaired != oldValue {
                onChange?()
            }
        }
    }

    public private(set) var problem: String? {
        didSet {
            if problem != oldValue {
                onChange?()
            }
        }
    }

    public var onChange: (() -> Void)?

    public let macID: DeviceID

    private let store: PairingStorePort
    private let random: RandomPort
    private let macName: String

    public init(store: PairingStorePort, identity: MacIdentityStorePort, random: RandomPort, macName: String) {
        self.store = store
        self.random = random
        self.macName = macName
        let (macID, identityProblem) = Self.loadIdentity(from: identity, random: random)
        self.macID = macID
        do {
            phones = try store.load()
            problem = identityProblem
        } catch {
            phones = []
            problem = identityProblem ?? Self.storageProblem(error)
        }
    }

    public var isPairing: Bool { invitation != nil }

    public func phone(_ id: DeviceID) -> PairedPhone? {
        phones.first { $0.id == id }
    }

    public func beginPairing() -> PairingInvitation {
        if let invitation {
            return invitation
        }
        let invitation = PairingInvitation(macID: macID, key: Self.randomKey(from: random), macName: macName)
        newlyPaired = nil
        self.invitation = invitation
        return invitation
    }

    public func endPairing() {
        invitation = nil
        newlyPaired = nil
    }

    public func credentials(includingPairedPhones: Bool) -> LinkCredentials {
        LinkCredentials(
            macID: macID,
            knownKeys: includingPairedPhones ? Dictionary(uniqueKeysWithValues: phones.map { ($0.id, $0.key) }) : [:],
            pendingKeys: invitation.map { [$0.key] } ?? []
        )
    }

    public func connected(_ id: DeviceID, with key: PairingKey, at date: Date) -> PairedPhone? {
        if let invitation, invitation.key == key {
            bind(id, with: key, at: date)
            self.invitation = nil
            newlyPaired = id
        } else if let index = phones.firstIndex(where: { $0.id == id && $0.key == key }) {
            phones[index].lastConnected = date
        }
        return phone(id)
    }

    public func rename(_ id: DeviceID, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = phones.firstIndex(where: { $0.id == id }) else {
            return
        }
        phones[index].name = trimmed
    }

    public func update(_ id: DeviceID, addresses: [ViewerEndpoint]) {
        guard let index = phones.firstIndex(where: { $0.id == id }) else {
            return
        }
        phones[index].addresses = addresses
    }

    public func forget(_ id: DeviceID) {
        phones.removeAll { $0.id == id }
        if newlyPaired == id {
            newlyPaired = nil
        }
    }

    private func bind(_ id: DeviceID, with key: PairingKey, at date: Date) {
        if let index = phones.firstIndex(where: { $0.id == id }) {
            phones[index].key = key
            phones[index].lastConnected = date
        } else {
            phones.append(PairedPhone(id: id, key: key, name: PairedPhone.unnamed, lastConnected: date))
        }
    }

    private func persist() {
        do {
            try store.save(phones)
        } catch {
            problem = Self.storageProblem(error)
        }
    }

    private static func loadIdentity(from identity: MacIdentityStorePort, random: RandomPort) -> (DeviceID, String?) {
        do {
            if let stored = try identity.load() {
                return (stored, nil)
            }
            let created = randomID(from: random)
            try identity.save(created)
            return (created, nil)
        } catch {
            return (randomID(from: random), storageProblem(error))
        }
    }

    private static func storageProblem(_ error: Error) -> String {
        "Paired phones could not be stored: \(error.localizedDescription)"
    }

    private static func randomID(from random: RandomPort) -> DeviceID {
        guard let id = DeviceID(bytes: random.bytes(count: DeviceID.length)) else {
            preconditionFailure("RandomPort returned the wrong number of bytes")
        }
        return id
    }

    private static func randomKey(from random: RandomPort) -> PairingKey {
        guard let key = PairingKey(bytes: random.bytes(count: PairingKey.length)) else {
            preconditionFailure("RandomPort returned the wrong number of bytes")
        }
        return key
    }
}

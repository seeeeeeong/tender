import Foundation
import TenderDomain
import XCTest
@testable import TenderApplication

@MainActor
final class PairingServiceTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 5_000)

    func testCreatesAndStoresAMacIDOnFirstLaunch() {
        let identity = InMemoryIdentityStore(nil)

        let pairing = makePairing(identity: identity)

        XCTAssertEqual(pairing.macID, DeviceID(bytes: Data(repeating: 0x40, count: 16)))
        XCTAssertEqual(identity.id, pairing.macID)
    }

    func testKeepsTheStoredMacID() {
        XCTAssertEqual(makePairing().macID, TestPhones.macID)
    }

    func testLoadsPairedPhones() {
        XCTAssertEqual(makePairing().phones, [TestPhones.fold])
    }

    func testUnreadableStoreIsReported() {
        let store = InMemoryPairingStore()
        store.failure = DescribedError("keychain locked")

        let pairing = makePairing(store: store)

        XCTAssertEqual(pairing.phones, [])
        XCTAssertEqual(pairing.problem, "Paired phones could not be stored: keychain locked")
    }

    func testBeginPairingCreatesARandomPendingKey() {
        let pairing = makePairing()

        let invitation = pairing.beginPairing()

        XCTAssertEqual(invitation.key, CountingRandom.key(filledWith: 0x40))
        XCTAssertEqual(invitation.macID, TestPhones.macID)
        XCTAssertEqual(invitation.macName, "Lee's Mac")
        XCTAssertTrue(pairing.isPairing)
        XCTAssertEqual(pairing.beginPairing(), invitation)
    }

    func testCredentialsOutsidePairingHoldKnownKeysOnly() {
        let credentials = makePairing().credentials(includingPairedPhones: true)

        XCTAssertEqual(credentials.macID, TestPhones.macID)
        XCTAssertEqual(credentials.knownKeys, [TestPhones.fold.id: TestPhones.fold.key])
        XCTAssertEqual(credentials.pendingKeys, [])
    }

    func testPairingCredentialsCanLeavePairedPhonesOut() {
        let pairing = makePairing()
        let invitation = pairing.beginPairing()

        let credentials = pairing.credentials(includingPairedPhones: false)

        XCTAssertEqual(credentials.knownKeys, [:])
        XCTAssertEqual(credentials.pendingKeys, [invitation.key])
    }

    func testPhoneAuthenticatingWithThePendingKeyIsBound() {
        let store = InMemoryPairingStore([TestPhones.fold])
        let pairing = makePairing(store: store)
        let invitation = pairing.beginPairing()

        let phone = pairing.connected(TestPhones.newcomer, with: invitation.key, at: now)

        let expected = PairedPhone(id: TestPhones.newcomer, key: invitation.key, name: PairedPhone.unnamed, lastConnected: now)
        XCTAssertEqual(phone, expected)
        XCTAssertEqual(store.phones, [TestPhones.fold, expected])
        XCTAssertEqual(pairing.newlyPaired, TestPhones.newcomer)
        XCTAssertFalse(pairing.isPairing)
    }

    func testRepairingReplacesTheKeyOfAKnownPhone() {
        let pairing = makePairing()
        let invitation = pairing.beginPairing()

        _ = pairing.connected(TestPhones.fold.id, with: invitation.key, at: now)

        XCTAssertEqual(pairing.phones.map(\.key), [invitation.key])
        XCTAssertEqual(pairing.phones.map(\.name), ["Fold"])
    }

    func testKnownPhoneRecordsTheConnectionTime() {
        let pairing = makePairing()

        XCTAssertEqual(pairing.connected(TestPhones.fold.id, with: TestPhones.fold.key, at: now)?.lastConnected, now)
    }

    func testUnknownKeyBindsNothing() {
        let pairing = makePairing()

        XCTAssertNil(pairing.connected(TestPhones.newcomer, with: TestPhones.fold.key, at: now))
        XCTAssertEqual(pairing.phones, [TestPhones.fold])
    }

    func testRenameTrimsAndIgnoresBlankNames() {
        let pairing = makePairing()

        pairing.rename(TestPhones.fold.id, to: "  Galaxy Z Fold8 \n")
        pairing.rename(TestPhones.fold.id, to: "   ")

        XCTAssertEqual(pairing.phone(TestPhones.fold.id)?.name, "Galaxy Z Fold8")
    }

    func testUnchangedValuesAreNotSavedAgain() {
        let store = InMemoryPairingStore([TestPhones.fold])
        let pairing = makePairing(store: store)

        pairing.rename(TestPhones.fold.id, to: "Fold")
        pairing.update(TestPhones.fold.id, addresses: [])

        XCTAssertEqual(store.saves, 0)
    }

    func testAddressesAreStored() {
        let store = InMemoryPairingStore([TestPhones.fold])
        let pairing = makePairing(store: store)
        let addresses = [ViewerEndpoint(host: "100.64.0.2")]

        pairing.update(TestPhones.fold.id, addresses: addresses)

        XCTAssertEqual(store.phones.first?.addresses, addresses)
    }

    func testForgetRemovesThePhone() {
        let store = InMemoryPairingStore([TestPhones.fold, TestPhones.tablet])
        let pairing = makePairing(store: store)

        pairing.forget(TestPhones.fold.id)

        XCTAssertEqual(store.phones, [TestPhones.tablet])
    }

    func testEndPairingDropsThePendingKey() {
        let pairing = makePairing()
        _ = pairing.beginPairing()

        pairing.endPairing()

        XCTAssertFalse(pairing.isPairing)
        XCTAssertEqual(pairing.credentials(includingPairedPhones: true).pendingKeys, [])
    }

    func testNotifiesChanges() {
        let pairing = makePairing()
        var notifications = 0
        pairing.onChange = { notifications += 1 }

        _ = pairing.beginPairing()
        pairing.forget(TestPhones.fold.id)
        pairing.endPairing()

        XCTAssertEqual(notifications, 3)
    }
}

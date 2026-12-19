import Foundation
import TenderApplication
import TenderDomain

enum PhoneIntroduction {
    private static let timeout: TimeInterval = 3

    @MainActor
    static func read(_ connection: PhoneConnection, into pairing: PairingService) async {
        let events = connection.events
        let reading = Task { @MainActor in
            var named = false
            var located = false
            for try await event in events {
                switch event {
                case let .phoneName(name):
                    pairing.rename(connection.phone.id, to: name)
                    named = true
                case let .addresses(addresses):
                    pairing.update(connection.phone.id, addresses: addresses)
                    located = true
                default:
                    break
                }
                if named && located {
                    return
                }
            }
        }
        let deadline = Task {
            try await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
            try? connection.link.close()
            reading.cancel()
        }
        _ = await reading.result
        deadline.cancel()
        try? connection.link.close()
    }
}

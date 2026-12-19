import TenderApplication
import TenderDomain

public struct PairingPrompt: Equatable {
    public let title: String
    public let detail: String
    public let showsCode: Bool
    public let isDone: Bool

    public init(invitation: PairingInvitation?, newlyPaired: PairedPhone?, state: ConnectionState) {
        if let newlyPaired {
            title = "Paired with \(newlyPaired.name)"
            detail = "Tender connects to this phone automatically from now on."
            showsCode = false
            isDone = true
        } else if invitation != nil {
            title = "Scan with your phone"
            detail = Self.waitingDetail(for: state)
            showsCode = true
            isDone = false
        } else {
            title = "Pairing closed"
            detail = "Choose Pair a Phone again to show a new code."
            showsCode = false
            isDone = true
        }
    }

    private static func waitingDetail(for state: ConnectionState) -> String {
        if case let .streaming(phone, _, _) = state {
            return "Open Tender on the new phone and scan this code. Pairing finishes once the stream to \(phone.name) ends."
        }
        return "Open Tender on the phone and scan this code. Tender finds the phone on the same network, on its hotspot or over USB."
    }
}

import TenderApplication
import TenderDomain

public struct ShortcutHint: Equatable {
    @MainActor public static let windowMoves = ShortcutHint(
        title: "Move a window to the phone",
        keys: [WindowShuttle.sendChord, WindowShuttle.returnChord].map(ChordText.text(for:)).joined(separator: "  ")
    )

    @MainActor public static func hint(for mode: StreamMode) -> ShortcutHint? {
        switch mode {
        case .extend: windowMoves
        case .mirror: nil
        }
    }

    public let title: String
    public let keys: String
}

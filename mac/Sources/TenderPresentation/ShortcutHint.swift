import TenderApplication
import TenderDomain

public struct ShortcutHint: Equatable, Identifiable {
    @MainActor public static let all = [
        ShortcutHint(keys: ChordText.text(for: WindowShuttle.sendChord), action: "Move the focused window to the phone"),
        ShortcutHint(keys: ChordText.text(for: WindowShuttle.returnChord), action: "Move it back to the Mac"),
    ]

    @MainActor public static func hints(for mode: StreamMode) -> [ShortcutHint] {
        switch mode {
        case .extend: all
        case .mirror: []
        }
    }

    public let keys: String
    public let action: String

    public var id: String { keys }
}

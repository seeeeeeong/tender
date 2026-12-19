import TenderDomain

public enum ChordText {
    public static func text(for chord: KeyChord) -> String {
        modifierSymbols(chord.modifiers) + keySymbol(chord.key)
    }

    private static func modifierSymbols(_ modifiers: Modifiers) -> String {
        [
            (Modifiers.control, "⌃"),
            (Modifiers.option, "⌥"),
            (Modifiers.shift, "⇧"),
            (Modifiers.command, "⌘"),
        ]
        .filter { modifiers.contains($0.0) }
        .map(\.1)
        .joined()
    }

    private static func keySymbol(_ key: Key) -> String {
        switch key {
        case .backspace: return "⌫"
        case .enter: return "↩"
        case .tab: return "⇥"
        case .escape: return "⎋"
        case .left: return "←"
        case .right: return "→"
        case .up: return "↑"
        case .down: return "↓"
        case .forwardDelete: return "⌦"
        case .leftBracket: return "["
        case .rightBracket: return "]"
        }
    }
}

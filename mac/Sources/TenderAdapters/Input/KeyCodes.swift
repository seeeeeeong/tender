import CoreGraphics
import TenderDomain

enum KeyCodes {
    static func virtualKey(for key: Key) -> CGKeyCode {
        switch key {
        case .backspace: 0x33
        case .enter: 0x24
        case .tab: 0x30
        case .escape: 0x35
        case .left: 0x7B
        case .right: 0x7C
        case .down: 0x7D
        case .up: 0x7E
        case .forwardDelete: 0x75
        case .leftBracket: 0x21
        case .rightBracket: 0x1E
        }
    }

    static func eventFlags(for key: Key, modifiers: Modifiers) -> CGEventFlags {
        var flags = eventFlags(for: modifiers)
        switch key {
        case .left, .right, .up, .down:
            flags.formUnion([.maskNumericPad, .maskSecondaryFn])
        case .forwardDelete:
            flags.insert(.maskSecondaryFn)
        case .backspace, .enter, .tab, .escape, .leftBracket, .rightBracket:
            break
        }
        return flags
    }

    static func eventFlags(for modifiers: Modifiers) -> CGEventFlags {
        let mapping: [(Modifiers, CGEventFlags)] = [
            (.shift, .maskShift),
            (.control, .maskControl),
            (.option, .maskAlternate),
            (.command, .maskCommand),
        ]
        return mapping.reduce(into: CGEventFlags()) { flags, pair in
            if modifiers.contains(pair.0) {
                flags.insert(pair.1)
            }
        }
    }
}

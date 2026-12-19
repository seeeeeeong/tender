import Carbon.HIToolbox
import TenderDomain

enum CarbonModifiers {
    static func mask(for modifiers: Modifiers) -> UInt32 {
        let mapping: [(Modifiers, Int)] = [
            (.shift, shiftKey),
            (.control, controlKey),
            (.option, optionKey),
            (.command, cmdKey),
        ]
        return mapping.reduce(into: UInt32(0)) { mask, pair in
            if modifiers.contains(pair.0) {
                mask |= UInt32(pair.1)
            }
        }
    }
}

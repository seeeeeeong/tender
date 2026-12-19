import TenderDomain

enum ScrcpyArguments {
    static let adbVariable = "ADB"

    static func arguments(for window: PhoneScreenWindow) -> [String] {
        var arguments = ["--serial", window.serial, "--window-title", window.title]
        if let frame = window.frame {
            arguments += [
                "--window-x", whole(frame.x),
                "--window-y", whole(frame.y),
                "--window-height", whole(frame.height),
            ]
        }
        return arguments
    }

    static func environment(_ base: [String: String], adb: String?) -> [String: String] {
        guard let adb else {
            return base
        }
        return base.merging([adbVariable: adb]) { _, located in located }
    }

    private static func whole(_ value: Double) -> String {
        String(Int(value.rounded()))
    }
}

import AppKit

public enum SystemSettingsPane {
    case screenRecording
    case accessibility

    public var url: URL {
        switch self {
        case .screenRecording:
            return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!
        case .accessibility:
            return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        }
    }

    @MainActor
    public func open() {
        NSWorkspace.shared.open(url)
    }
}

import TenderDomain

public enum StreamOptionText {
    public static func title(for mode: StreamMode) -> String {
        switch mode {
        case .extend: "Extend"
        case .mirror: "Mirror"
        }
    }

    public static func detail(for mode: StreamMode) -> String {
        switch mode {
        case .extend: "The phone is a separate display next to the Mac's."
        case .mirror: "The phone shows the Mac's main display."
        }
    }

    public static func title(for textSize: TextSize) -> String {
        switch textSize {
        case .larger: "Larger text"
        case .standard: "Default"
        case .moreSpace: "More space"
        }
    }
}

import TenderDomain

public enum StreamOptionText {
    public static func title(for mode: StreamMode) -> String {
        switch mode {
        case .extend: "Extend"
        case .mirror: "Mirror"
        }
    }

    public static func subtitle(for mode: StreamMode) -> String {
        switch mode {
        case .extend: "A second display"
        case .mirror: "Show this Mac"
        }
    }

    public static func title(for textSize: TextSize) -> String {
        switch textSize {
        case .larger: "Larger text"
        case .standard: "Default"
        case .moreSpace: "More space"
        }
    }

    public static func glyphScale(for textSize: TextSize) -> Double {
        switch textSize {
        case .larger: 1.2
        case .standard: 1
        case .moreSpace: 0.8
        }
    }
}

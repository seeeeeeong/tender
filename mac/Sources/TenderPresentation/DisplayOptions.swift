import TenderApplication
import TenderDomain

public struct DisplayOptions: Equatable {
    public struct ModeTile: Equatable, Identifiable {
        public let mode: StreamMode
        public let title: String
        public let subtitle: String
        public let isSelected: Bool

        public var id: StreamMode { mode }
    }

    public struct TextSizeSegment: Equatable, Identifiable {
        public let textSize: TextSize
        public let title: String
        public let glyphScale: Double
        public let isSelected: Bool

        public var id: TextSize { textSize }
    }

    public let tiles: [ModeTile]
    public let textSizes: [TextSizeSegment]
    public let shortcutHint: ShortcutHint?

    @MainActor
    public init(preferences: StreamPreferences) {
        tiles = StreamMode.allCases.map {
            ModeTile(
                mode: $0,
                title: StreamOptionText.title(for: $0),
                subtitle: StreamOptionText.subtitle(for: $0),
                isSelected: $0 == preferences.mode
            )
        }
        textSizes = Self.textSizes(for: preferences)
        shortcutHint = ShortcutHint.hint(for: preferences.mode)
    }

    public var showsTextSize: Bool { !textSizes.isEmpty }

    private static func textSizes(for preferences: StreamPreferences) -> [TextSizeSegment] {
        guard preferences.mode == .extend else {
            return []
        }
        return TextSize.allCases.map {
            TextSizeSegment(
                textSize: $0,
                title: StreamOptionText.title(for: $0),
                glyphScale: StreamOptionText.glyphScale(for: $0),
                isSelected: $0 == preferences.textSize
            )
        }
    }
}

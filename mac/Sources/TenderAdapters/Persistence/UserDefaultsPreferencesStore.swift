import Foundation
import TenderDomain

public final class UserDefaultsPreferencesStore: StreamPreferencesStorePort {
    public static let modeKey = "streamMode"
    public static let textSizeKey = "textSize"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> StreamPreferences {
        StreamPreferences(
            mode: defaults.string(forKey: Self.modeKey).flatMap(StreamMode.init(rawValue:)) ?? StreamPreferences.standard.mode,
            textSize: defaults.string(forKey: Self.textSizeKey).flatMap(TextSize.init(rawValue:)) ?? StreamPreferences.standard.textSize
        )
    }

    public func save(_ preferences: StreamPreferences) {
        defaults.set(preferences.mode.rawValue, forKey: Self.modeKey)
        defaults.set(preferences.textSize.rawValue, forKey: Self.textSizeKey)
    }
}

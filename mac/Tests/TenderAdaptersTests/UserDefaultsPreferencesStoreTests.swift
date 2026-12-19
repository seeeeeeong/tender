import Foundation
import TenderDomain
import XCTest
@testable import TenderAdapters

final class UserDefaultsPreferencesStoreTests: XCTestCase {
    private var suiteName = ""
    private var defaults: UserDefaults!

    override func setUp() {
        suiteName = "tender.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testStandardWhenNothingWasSaved() {
        XCTAssertEqual(UserDefaultsPreferencesStore(defaults: defaults).load(), .standard)
    }

    func testRoundTrip() {
        let preferences = StreamPreferences(mode: .mirror, textSize: .moreSpace)

        UserDefaultsPreferencesStore(defaults: defaults).save(preferences)

        XCTAssertEqual(UserDefaultsPreferencesStore(defaults: defaults).load(), preferences)
    }

    func testUnknownValuesFallBackSeparately() {
        defaults.set("sideways", forKey: UserDefaultsPreferencesStore.modeKey)
        defaults.set(TextSize.larger.rawValue, forKey: UserDefaultsPreferencesStore.textSizeKey)

        XCTAssertEqual(
            UserDefaultsPreferencesStore(defaults: defaults).load(),
            StreamPreferences(mode: .extend, textSize: .larger)
        )
    }
}

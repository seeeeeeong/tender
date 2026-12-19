import Foundation

enum AppVersion {
    static var text: String {
        guard let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String else {
            return "Tender (development build)"
        }
        return "Tender \(version)"
    }
}

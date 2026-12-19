import TenderApplication
import TenderDomain

public struct PhoneScreenRow: Equatable {
    public static let scrcpyInstallCommand = "brew install scrcpy"
    public static let adbInstallCommand = "brew install --cask android-platform-tools"

    public enum Action: Equatable {
        case unavailable
        case show(AttachedPhone)
        case choose([PhoneChoice])
        case hide
        case copy(command: String)
    }

    public let title: String
    public let detail: String?
    public let action: Action

    public init(state: PhoneScreenState, problem: String? = nil) {
        let detail: String?
        switch state {
        case .checking:
            title = "Show Phone Screen"
            detail = nil
            action = .unavailable
        case .scrcpyMissing:
            title = "scrcpy is not installed"
            detail = Self.scrcpyInstallCommand
            action = .copy(command: Self.scrcpyInstallCommand)
        case .adbMissing:
            title = "adb is not installed"
            detail = Self.adbInstallCommand
            action = .copy(command: Self.adbInstallCommand)
        case .blockedByMirroring:
            title = "Show Phone Screen"
            detail = "Unavailable while mirroring"
            action = .unavailable
        case let .ready(phones):
            title = "Show Phone Screen"
            switch phones.count {
            case 0:
                detail = "Connect the phone over USB with USB debugging on"
                action = .unavailable
            case 1:
                detail = nil
                action = .show(phones[0])
            default:
                detail = nil
                action = .choose(phones.map(PhoneChoice.init))
            }
        case let .showing(phone):
            title = "Hide Phone Screen"
            detail = PhoneChoice(phone: phone).title
            action = .hide
        }
        self.detail = problem ?? detail
    }

    public var copyTitle: String { "Copy Command" }
}

public struct PhoneChoice: Equatable, Identifiable {
    public let phone: AttachedPhone

    public init(phone: AttachedPhone) {
        self.phone = phone
    }

    public var id: String { phone.serial }

    public var title: String {
        phone.model.map { "\($0) (\(phone.serial))" } ?? phone.serial
    }
}

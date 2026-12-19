import Foundation

public enum PhoneScreenAvailability: Equatable, Sendable {
    case available
    case scrcpyMissing
    case adbMissing
}

public struct AttachedPhone: Equatable, Hashable, Sendable {
    public let serial: String
    public let model: String?

    public init(serial: String, model: String? = nil) {
        self.serial = serial
        self.model = model
    }
}

public struct PhoneScreenExit: Equatable, Sendable {
    public let runTime: TimeInterval
    public let lastErrorLine: String?

    public init(runTime: TimeInterval, lastErrorLine: String?) {
        self.runTime = runTime
        self.lastErrorLine = lastErrorLine
    }
}

public struct PhoneScreenWindow: Equatable, Sendable {
    public let serial: String
    public let title: String
    public let frame: ScreenRect?

    public init(serial: String, title: String, frame: ScreenRect?) {
        self.serial = serial
        self.title = title
        self.frame = frame
    }
}

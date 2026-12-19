import Foundation
import TenderDomain

public enum ScrcpyError: Error, Equatable {
    case notInstalled
}

extension ScrcpyError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .notInstalled:
            return "scrcpy is not installed"
        }
    }
}

@MainActor
public final class ScrcpyPhoneScreen: PhoneScreenPort {
    private static let toolDirectories = ["/opt/homebrew/bin", "/usr/local/bin"]

    private let environment: [String: String]
    private let homeDirectory: String
    private var process: Process?

    public init(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        homeDirectory: String = NSHomeDirectory()
    ) {
        self.environment = environment
        self.homeDirectory = homeDirectory
    }

    public var isRunning: Bool {
        process?.isRunning ?? false
    }

    public func availability() -> PhoneScreenAvailability {
        guard scrcpyPath() != nil else {
            return .scrcpyMissing
        }
        guard adbPath() != nil else {
            return .adbMissing
        }
        return .available
    }

    public func attachedPhones() async -> [AttachedPhone] {
        guard let adb = adbPath() else {
            return []
        }
        return AdbDevices.phones(from: await Self.output(of: adb, arguments: ["devices", "-l"]))
    }

    public func start(_ window: PhoneScreenWindow, onExit: @escaping @MainActor () -> Void) throws {
        guard let scrcpy = scrcpyPath() else {
            throw ScrcpyError.notInstalled
        }
        stop()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: scrcpy)
        process.arguments = ScrcpyArguments.arguments(for: window)
        process.environment = ScrcpyArguments.environment(environment, adb: adbPath())
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { [weak self] ended in
            Task { @MainActor in
                guard let self, self.process === ended else {
                    return
                }
                self.process = nil
                onExit()
            }
        }
        try process.run()
        self.process = process
    }

    public func stop() {
        guard let process else {
            return
        }
        self.process = nil
        if process.isRunning {
            process.terminate()
        }
    }

    private func scrcpyPath() -> String? {
        locate("scrcpy", preferring: Self.toolDirectories.map { "\($0)/scrcpy" })
    }

    private func adbPath() -> String? {
        locate("adb", preferring: Self.toolDirectories.map { "\($0)/adb" } + ["\(homeDirectory)/Library/Android/sdk/platform-tools/adb"])
    }

    private func locate(_ name: String, preferring candidates: [String]) -> String? {
        ToolLocator.locate(name, preferring: candidates, searchPath: environment["PATH"]) {
            FileManager.default.isExecutableFile(atPath: $0)
        }
    }

    private nonisolated static func output(of executable: String, arguments: [String]) async -> String {
        await Task.detached {
            let process = Process()
            let pipe = Pipe()
            process.executableURL = URL(fileURLWithPath: executable)
            process.arguments = arguments
            process.standardInput = FileHandle.nullDevice
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            do {
                try process.run()
            } catch {
                return ""
            }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return String(decoding: data, as: UTF8.self)
        }.value
    }
}

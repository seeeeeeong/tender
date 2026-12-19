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
    public static let probeTimeout: TimeInterval = 3

    private static let errorDrainNanoseconds: UInt64 = 100_000_000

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
        let output = await TimedProcess.output(of: adb, arguments: ["devices", "-l"], timeout: Self.probeTimeout)
        return output.map(AdbDevices.phones(from:)) ?? []
    }

    public func start(_ window: PhoneScreenWindow, onExit: @escaping @MainActor (PhoneScreenExit) -> Void) throws {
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
        let errors = Pipe()
        let lastError = ErrorTail()
        process.standardError = errors
        errors.fileHandleForReading.readabilityHandler = { handle in
            let chunk = handle.availableData
            if chunk.isEmpty {
                handle.readabilityHandler = nil
            } else {
                lastError.append(chunk)
            }
        }
        let startedAt = Date()
        process.terminationHandler = { [weak self] ended in
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: Self.errorDrainNanoseconds)
                errors.fileHandleForReading.readabilityHandler = nil
                guard let self, self.process === ended else {
                    return
                }
                self.process = nil
                onExit(PhoneScreenExit(runTime: Date().timeIntervalSince(startedAt), lastErrorLine: lastError.line))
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
}

final class ErrorTail: @unchecked Sendable {
    private static let keptBytes = 4_096

    private let lock = NSLock()
    private var data = Data()

    func append(_ chunk: Data) {
        lock.lock()
        data.append(chunk)
        if data.count > Self.keptBytes {
            data = data.suffix(Self.keptBytes)
        }
        lock.unlock()
    }

    var line: String? {
        lock.lock()
        defer { lock.unlock() }
        return LastLine.of(String(decoding: data, as: UTF8.self))
    }
}

import Foundation

enum TimedProcess {
    static let drainGrace: TimeInterval = 0.2

    static func output(of executable: String, arguments: [String], timeout: TimeInterval) async -> String? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: run(executable, arguments: arguments, timeout: timeout))
            }
        }
    }

    private static func run(_ executable: String, arguments: [String], timeout: TimeInterval) -> String? {
        let process = Process()
        let pipe = Pipe()
        let collected = OutputBuffer()
        let finished = DispatchSemaphore(value: 0)
        let drained = DispatchSemaphore(value: 0)
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        pipe.fileHandleForReading.readabilityHandler = { handle in
            let chunk = handle.availableData
            if chunk.isEmpty {
                handle.readabilityHandler = nil
                drained.signal()
            } else {
                collected.append(chunk)
            }
        }
        process.terminationHandler = { _ in
            finished.signal()
        }
        do {
            try process.run()
        } catch {
            pipe.fileHandleForReading.readabilityHandler = nil
            return nil
        }
        guard finished.wait(timeout: .now() + timeout) == .success else {
            pipe.fileHandleForReading.readabilityHandler = nil
            kill(process.processIdentifier, SIGKILL)
            return nil
        }
        _ = drained.wait(timeout: .now() + drainGrace)
        pipe.fileHandleForReading.readabilityHandler = nil
        return collected.text
    }
}

final class OutputBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private var data = Data()

    func append(_ chunk: Data) {
        lock.lock()
        data.append(chunk)
        lock.unlock()
    }

    var text: String {
        lock.lock()
        defer { lock.unlock() }
        return String(decoding: data, as: UTF8.self)
    }
}

import Darwin
import Foundation

enum CLIProcessError: LocalizedError {
    case failed(String)
    case cancelled

    var errorDescription: String? {
        switch self {
        case .failed(let message): return message
        case .cancelled: return "Process was cancelled."
        }
    }
}

enum CLIProcessRunner {
    private final class ActiveProcessRegistry: @unchecked Sendable {
        static let shared = ActiveProcessRegistry()
        private let lock = NSLock()
        private var activeProcess: Process?

        func register(_ process: Process) {
            lock.lock()
            defer { lock.unlock() }
            activeProcess = process
        }

        func unregister(_ process: Process) {
            lock.lock()
            defer { lock.unlock() }
            if activeProcess === process {
                activeProcess = nil
            }
        }

        func terminateActive() {
            lock.lock()
            let process = activeProcess
            activeProcess = nil
            lock.unlock()

            guard let process, process.isRunning else { return }
            process.terminate()

            Task.detached {
                try? await Task.sleep(for: .seconds(1))
                if process.isRunning {
                    kill(process.processIdentifier, SIGKILL)
                }
            }
        }
    }

    private final class ProcessOutputCollector: @unchecked Sendable {
        private let lock = NSLock()
        private var data = Data()

        func append(_ newData: Data) {
            guard !newData.isEmpty else { return }
            lock.lock()
            data.append(newData)
            lock.unlock()
        }

        var stringValue: String {
            lock.lock()
            defer { lock.unlock() }
            return String(data: data, encoding: .utf8) ?? ""
        }
    }

    static func terminateActive() {
        ActiveProcessRegistry.shared.terminateActive()
    }

    static func run(
        executable: URL,
        arguments: [String],
        label: String? = nil
    ) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = executable
            process.arguments = arguments

            let stdout = Pipe()
            let stderr = Pipe()
            process.standardOutput = stdout
            process.standardError = stderr
            let output = ProcessOutputCollector()

            ActiveProcessRegistry.shared.register(process)

            stdout.fileHandleForReading.readabilityHandler = { handle in
                output.append(handle.availableData)
            }
            stderr.fileHandleForReading.readabilityHandler = { handle in
                output.append(handle.availableData)
            }

            process.terminationHandler = { process in
                ActiveProcessRegistry.shared.unregister(process)
                stdout.fileHandleForReading.readabilityHandler = nil
                stderr.fileHandleForReading.readabilityHandler = nil
                output.append(stdout.fileHandleForReading.availableData)
                output.append(stderr.fileHandleForReading.availableData)
                let combined = output.stringValue

                if process.terminationReason == .exit
                    && (process.terminationStatus == SIGTERM
                        || process.terminationStatus == SIGKILL)
                {
                    continuation.resume(throwing: CLIProcessError.cancelled)
                    return
                }

                if process.terminationStatus == 0 {
                    continuation.resume(returning: combined)
                } else {
                    let prefix = label.map { "\($0): " } ?? ""
                    continuation.resume(
                        throwing: CLIProcessError.failed(
                            prefix + combined.trimmingCharacters(in: .whitespacesAndNewlines)
                        )
                    )
                }
            }

            do {
                try process.run()
            } catch {
                ActiveProcessRegistry.shared.unregister(process)
                continuation.resume(throwing: error)
            }
        }
    }

    static func runStreaming(
        executable: URL,
        arguments: [String],
        onLine: @escaping @Sendable (String) -> Void
    ) async throws {
        try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<Void, Error>) in
            let process = Process()
            process.executableURL = executable
            process.arguments = arguments

            let stdout = Pipe()
            let stderr = Pipe()
            process.standardOutput = stdout
            process.standardError = stderr

            ActiveProcessRegistry.shared.register(process)

            stdout.fileHandleForReading.readabilityHandler = { handle in
                let data = handle.availableData
                guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return }
                for line in text.split(whereSeparator: \.isNewline) {
                    onLine(String(line))
                }
            }

            process.terminationHandler = { process in
                ActiveProcessRegistry.shared.unregister(process)
                stdout.fileHandleForReading.readabilityHandler = nil

                if process.terminationReason == .exit
                    && (process.terminationStatus == SIGTERM
                        || process.terminationStatus == SIGKILL)
                {
                    continuation.resume(throwing: CLIProcessError.cancelled)
                    return
                }

                if process.terminationStatus == 0 {
                    continuation.resume()
                } else {
                    let errData = stderr.fileHandleForReading.readDataToEndOfFile()
                    let message = String(data: errData, encoding: .utf8) ?? "Process failed"
                    continuation.resume(
                        throwing: CLIProcessError.failed(
                            message.trimmingCharacters(in: .whitespacesAndNewlines)
                        )
                    )
                }
            }

            do {
                try process.run()
            } catch {
                ActiveProcessRegistry.shared.unregister(process)
                continuation.resume(throwing: error)
            }
        }
    }
}

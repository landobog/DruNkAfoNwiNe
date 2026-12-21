import Foundation

public struct WineProcessResult: Equatable, Sendable {
    public let exitCode: Int32
    public let stdout: String
    public let stderr: String
}

public enum WineProcessError: LocalizedError, Sendable {
    case binaryMissing(URL)
    case launchFailed(String)

    public var errorDescription: String? {
        switch self {
        case .binaryMissing(let url):
            return "Wine binary not found at \(url.path)."
        case .launchFailed(let message):
            return "Failed to launch Wine process: \(message)"
        }
    }
}

/// Async Swift `Process()` wrapper running Wine off the main actor so SwiftUI stays at 60fps.
public actor WineProcessRunner {
    public typealias LogHandler = @Sendable (String) -> Void

    private var activeProcesses: [UUID: Process] = [:]

    public init() {}

    public func runningProcessCount() -> Int {
        activeProcesses.count
    }

    @discardableResult
    public func run(
        executableURL: URL,
        arguments: [String],
        environment: [String: String],
        workingDirectoryURL: URL? = nil,
        onLog: LogHandler? = nil
    ) async throws -> WineProcessResult {
        guard FileManager.default.isExecutableFile(atPath: executableURL.path) else {
            throw WineProcessError.binaryMissing(executableURL)
        }

        let runID = UUID()
        let process = Process()
        process.executableURL = executableURL
        process.arguments = arguments
        process.environment = environment
        if let workingDirectoryURL {
            process.currentDirectoryURL = workingDirectoryURL
        }

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        let stdoutAccumulator = LockedDataBuffer()
        let stderrAccumulator = LockedDataBuffer()

        stdoutPipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            stdoutAccumulator.append(data)
            if let text = String(data: data, encoding: .utf8) {
                for line in text.split(whereSeparator: \.isNewline) {
                    onLog?("[OUT] \(line)")
                }
            }
        }

        stderrPipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            stderrAccumulator.append(data)
            if let text = String(data: data, encoding: .utf8) {
                for line in text.split(whereSeparator: \.isNewline) {
                    onLog?("[ERR] \(line)")
                }
            }
        }

        activeProcesses[runID] = process
        defer { removeProcess(runID: runID) }

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                process.terminationHandler = { finishedProcess in
                    stdoutPipe.fileHandleForReading.readabilityHandler = nil
                    stderrPipe.fileHandleForReading.readabilityHandler = nil

                    let remainingOut = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                    let remainingErr = stderrPipe.fileHandleForReading.readDataToEndOfFile()
                    stdoutAccumulator.append(remainingOut)
                    stderrAccumulator.append(remainingErr)

                    let result = WineProcessResult(
                        exitCode: finishedProcess.terminationStatus,
                        stdout: String(decoding: stdoutAccumulator.snapshot(), as: UTF8.self),
                        stderr: String(decoding: stderrAccumulator.snapshot(), as: UTF8.self)
                    )
                    continuation.resume(returning: result)
                }

                do {
                    try process.run()
                } catch {
                    stdoutPipe.fileHandleForReading.readabilityHandler = nil
                    stderrPipe.fileHandleForReading.readabilityHandler = nil
                    continuation.resume(throwing: WineProcessError.launchFailed(error.localizedDescription))
                }
            }
        } onCancel: {
            Task { await self.terminate(runID: runID) }
        }
    }

    public func terminateAll() {
        for (_, process) in activeProcesses where process.isRunning {
            process.terminate()
        }
        activeProcesses.removeAll()
    }

    private func terminate(runID: UUID) {
        if let process = activeProcesses[runID], process.isRunning {
            process.terminate()
        }
        activeProcesses.removeValue(forKey: runID)
    }

    private func removeProcess(runID: UUID) {
        activeProcesses.removeValue(forKey: runID)
    }
}

private final class LockedDataBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private var storage = Data()

    func append(_ data: Data) {
        guard !data.isEmpty else { return }
        lock.lock()
        storage.append(data)
        lock.unlock()
    }

    func snapshot() -> Data {
        lock.lock()
        let copy = storage
        lock.unlock()
        return copy
    }
}

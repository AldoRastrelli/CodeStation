import Foundation

struct ClaudeAuthStatus: Equatable, Decodable {
    let loggedIn: Bool
    var email: String?
    var subscriptionType: String?

    var summary: String {
        guard loggedIn else { return Strings.Accounts.notLoggedIn }
        return [email ?? Strings.Accounts.loggedIn, subscriptionType?.capitalized]
            .compactMap { $0 }
            .joined(separator: Strings.Accounts.statusSeparator)
    }
}

struct ClaudeCommandResult: Equatable {
    let exitCode: Int32
    let output: String
}

enum ClaudeAuth {
    static let statusCommand = "exec claude auth status --json"
    // Opens the browser and waits there until the login finishes.
    static let loginCommand = "exec claude auth login"

    // The default login leaves an inherited CLAUDE_CONFIG_DIR alone, as the
    // terminals do.
    static func environment(configDirectory: String?, base: [String: String]) -> [String: String] {
        var environment = base
        if let configDirectory {
            environment[Strings.Shell.claudeConfigDirKey] = configDirectory
        }
        return environment
    }

    // The user's shell setup can print around the JSON, so only the object is read.
    static func parseStatus(_ output: String) -> ClaudeAuthStatus? {
        guard let start = output.firstIndex(of: "{"),
              let end = output.lastIndex(of: "}"),
              start < end else { return nil }
        return try? JSONDecoder().decode(ClaudeAuthStatus.self, from: Data(output[start...end].utf8))
    }

    /// Runs a command in the user's login shell, where `claude` is on the PATH.
    /// Cancelling the task stops the command.
    static func run(_ command: String, configDirectory: String?) async -> ClaudeCommandResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: ShellUtils.defaultShell())
        process.arguments = ["-lic", command]
        process.environment = environment(configDirectory: configDirectory, base: ProcessInfo.processInfo.environment)
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let pipe = Pipe()
        process.standardOutput = pipe
        let output = OutputBuffer()
        pipe.fileHandleForReading.readabilityHandler = { output.append($0.availableData) }

        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                process.terminationHandler = { finished in
                    pipe.fileHandleForReading.readabilityHandler = nil
                    continuation.resume(returning: ClaudeCommandResult(exitCode: finished.terminationStatus, output: output.text))
                }
                do {
                    try process.run()
                } catch {
                    pipe.fileHandleForReading.readabilityHandler = nil
                    process.terminationHandler = nil
                    continuation.resume(returning: ClaudeCommandResult(exitCode: -1, output: ""))
                }
            }
        } onCancel: {
            if process.isRunning { process.terminate() }
        }
    }

    private final class OutputBuffer: @unchecked Sendable {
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
}

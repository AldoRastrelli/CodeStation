import XCTest
@testable import CodeStation

// Runs the generated zsh startup file in a real interactive zsh, because the
// account switch depends on zsh applying a preexec export to the command that
// is about to run.
final class AccountShellHookTests: XCTestCase {

    private var workDirectory: URL!
    private var accountFile: URL!
    private var pty: TerminalPTY!
    private var output = ""

    override func setUpWithError() throws {
        try super.setUpWithError()
        workDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("codestation-shell-hook-\(UUID().uuidString)")
        let zdotdir = workDirectory.appendingPathComponent("zdot")
        let emptyHome = workDirectory.appendingPathComponent("home")
        try FileManager.default.createDirectory(at: zdotdir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: emptyHome, withIntermediateDirectories: true)
        try ShellUtils.zshRC(realHome: emptyHome.path)
            .write(to: zdotdir.appendingPathComponent(Strings.Shell.zshrcFilename), atomically: true, encoding: .utf8)
        accountFile = SessionAccountFile.url(for: UUID(), in: workDirectory)
    }

    override func tearDown() {
        pty?.terminate()
        pty = nil
        try? FileManager.default.removeItem(at: workDirectory)
        super.tearDown()
    }

    private func startShell(configDirectory: String?, inherited: [String] = []) {
        SessionAccountFile.write(configDirectory: configDirectory, to: accountFile)
        var env = [
            "PATH=/usr/bin:/bin",
            "TERM=dumb",
            "HOME=\(workDirectory.appendingPathComponent("home").path)",
            "\(Strings.Shell.zdotdirPrefix)\(workDirectory.appendingPathComponent("zdot").path)",
        ] + inherited
        ShellUtils.applyAccount(configDirectory: configDirectory, accountFilePath: accountFile.path, to: &env)

        pty = TerminalPTY()
        pty.onOutput = { [weak self] data in
            self?.output += String(decoding: data, as: UTF8.self)
        }
        pty.start(
            executable: "/bin/zsh",
            args: ["zsh", "-i"],
            environment: env,
            currentDirectory: workDirectory.path,
            columns: 200,
            rows: 24
        )
    }

    // The marker is computed by the shell, so it shows up in the command's
    // output but not in the echoed command line.
    private func configDirectorySeenByNextCommand(file: StaticString = #filePath, line: UInt = #line) -> String? {
        output = ""
        pty.write(Data("printf 'DIR<%s>END%d\\n' \"$(/usr/bin/printenv CLAUDE_CONFIG_DIR)\" $((40+2))\n".utf8))
        let done = expectation(description: "command output")
        let deadline = Date().addingTimeInterval(10)
        func poll() {
            if output.contains("END42") || Date() > deadline {
                done.fulfill()
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { poll() }
            }
        }
        poll()
        wait(for: [done], timeout: 12)
        guard let end = output.range(of: ">END42"),
              let start = output.range(of: "DIR<", options: .backwards, range: output.startIndex..<end.lowerBound) else {
            XCTFail("No command output, got: \(output)", file: file, line: line)
            return nil
        }
        let value = String(output[start.upperBound..<end.lowerBound])
        return value.isEmpty ? nil : value
    }

    func testTerminalStartsOnItsAccount() {
        startShell(configDirectory: "/tmp/claude personal")
        XCTAssertEqual(configDirectorySeenByNextCommand(), "/tmp/claude personal")
    }

    func testDefaultLoginTerminalHasNoConfigDirectory() {
        startShell(configDirectory: nil)
        XCTAssertNil(configDirectorySeenByNextCommand())
    }

    func testDefaultLoginTerminalKeepsAnInheritedConfigDirectory() {
        startShell(configDirectory: nil, inherited: ["CLAUDE_CONFIG_DIR=/inherited"])
        XCTAssertEqual(configDirectorySeenByNextCommand(), "/inherited")
    }

    func testNextCommandUsesTheAccountTheEnvironmentMovedTo() {
        startShell(configDirectory: "/tmp/claude-a")
        XCTAssertEqual(configDirectorySeenByNextCommand(), "/tmp/claude-a")

        SessionAccountFile.write(configDirectory: "/tmp/claude-b", to: accountFile)
        XCTAssertEqual(configDirectorySeenByNextCommand(), "/tmp/claude-b")
    }

    func testMovingToTheDefaultLoginClearsTheConfigDirectory() {
        startShell(configDirectory: "/tmp/claude-a")
        XCTAssertEqual(configDirectorySeenByNextCommand(), "/tmp/claude-a")

        SessionAccountFile.write(configDirectory: nil, to: accountFile)
        XCTAssertNil(configDirectorySeenByNextCommand())
    }

    func testMovingFromTheDefaultLoginSetsTheConfigDirectory() {
        startShell(configDirectory: nil)
        XCTAssertNil(configDirectorySeenByNextCommand())

        SessionAccountFile.write(configDirectory: "/tmp/claude-b", to: accountFile)
        XCTAssertEqual(configDirectorySeenByNextCommand(), "/tmp/claude-b")
    }
}

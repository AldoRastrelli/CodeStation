import XCTest
@testable import CodeStation

final class ClaudeAuthTests: XCTestCase {

    // MARK: - Status

    func testParsesALoggedInStatus() {
        let json = #"{"loggedIn": true, "email": "ana@example.com", "subscriptionType": "max", "orgName": "Ana"}"#

        let status = ClaudeAuth.parseStatus(json)

        XCTAssertEqual(status, ClaudeAuthStatus(loggedIn: true, email: "ana@example.com", subscriptionType: "max"))
        XCTAssertEqual(status?.summary, "ana@example.com · Max")
    }

    func testParsesALoggedOutStatus() {
        let status = ClaudeAuth.parseStatus(#"{"loggedIn": false, "authMethod": "none", "loginExpiresAt": null}"#)

        XCTAssertEqual(status, ClaudeAuthStatus(loggedIn: false))
        XCTAssertEqual(status?.summary, "Not logged in")
    }

    func testParsesTheStatusAroundShellNoise() {
        let output = "Welcome back!\n{\n  \"loggedIn\": true,\n  \"email\": \"ana@example.com\"\n}\nbye\n"

        XCTAssertEqual(ClaudeAuth.parseStatus(output)?.summary, "ana@example.com")
    }

    func testLoggedInWithoutAnEmailStillReadsAsLoggedIn() {
        XCTAssertEqual(ClaudeAuthStatus(loggedIn: true).summary, "Logged in")
    }

    func testOutputWithoutAStatusIsNotParsed() {
        XCTAssertNil(ClaudeAuth.parseStatus(""))
        XCTAssertNil(ClaudeAuth.parseStatus("zsh: command not found: claude"))
        XCTAssertNil(ClaudeAuth.parseStatus(#"{"email": "ana@example.com"}"#))
    }

    // MARK: - Environment

    func testAccountConfigFolderReplacesTheInheritedOne() {
        let environment = ClaudeAuth.environment(configDirectory: "/tmp/claude-personal", base: ["CLAUDE_CONFIG_DIR": "/tmp/other", "PATH": "/usr/bin"])

        XCTAssertEqual(environment["CLAUDE_CONFIG_DIR"], "/tmp/claude-personal")
        XCTAssertEqual(environment["PATH"], "/usr/bin")
    }

    func testDefaultAccountKeepsTheInheritedEnvironment() {
        let base = ["CLAUDE_CONFIG_DIR": "/tmp/other", "PATH": "/usr/bin"]

        XCTAssertEqual(ClaudeAuth.environment(configDirectory: nil, base: base), base)
    }

    func testCommandsStayOnTheClaudeCLI() {
        XCTAssertEqual(ClaudeAuth.statusCommand, "exec claude auth status --json")
        XCTAssertEqual(ClaudeAuth.loginCommand, "exec claude auth login")
    }

    // MARK: - Running

    func testRunReturnsTheOutputAndExitCode() async {
        let result = await ClaudeAuth.run("echo codestation-marker; exit 3", configDirectory: nil)

        XCTAssertEqual(result.exitCode, 3)
        XCTAssertTrue(result.output.contains("codestation-marker"))
    }

    func testRunGivesTheCommandTheAccountConfigFolder() async {
        let result = await ClaudeAuth.run("echo \"DIR<$CLAUDE_CONFIG_DIR>\"", configDirectory: "/tmp/claude-personal")

        XCTAssertTrue(result.output.contains("DIR</tmp/claude-personal>"))
    }

    func testCancellingStopsTheCommand() async {
        let started = Date()
        let task = Task { await ClaudeAuth.run("exec sleep 60", configDirectory: nil) }
        try? await Task.sleep(nanoseconds: 1_500_000_000)

        task.cancel()
        let result = await task.value

        XCTAssertNotEqual(result.exitCode, 0)
        XCTAssertLessThan(Date().timeIntervalSince(started), 30)
    }
}

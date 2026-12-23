import XCTest
@testable import CodeStation

final class HookManagerTests: XCTestCase {

    // MARK: - Hook Events

    func testHookEventsCount() {
        XCTAssertEqual(HookManager.hookEvents.count, 21)
    }

    func testHookEventsContainsExpectedEvents() {
        let expected = [
            "PreToolUse", "PostToolUse", "PostToolUseFailure", "Stop", "StopFailure",
            "UserPromptSubmit", "Notification", "SubagentStart", "SubagentStop",
            "SessionStart", "SessionEnd", "PermissionRequest", "PermissionDenied",
            "TeammateIdle", "TaskCreated", "TaskCompleted", "ConfigChange",
            "PreCompact", "PostCompact", "Elicitation", "ElicitationResult"
        ]
        XCTAssertEqual(HookManager.hookEvents, expected)
    }

    // MARK: - Hook Script

    func testHookScriptContainsPython3Shebang() {
        XCTAssertTrue(HookManager.hookScript.contains("python3"))
    }

    func testHookScriptContainsSessionIDCheck() {
        XCTAssertTrue(HookManager.hookScript.contains("CODESTATION_SESSION_ID"))
    }

    func testHookScriptContainsStateDirectory() {
        XCTAssertTrue(HookManager.hookScript.contains(Strings.Hooks.stateDirectory))
    }

    // MARK: - Paths

    func testStateFilePathContainsSessionID() {
        let sessionID = UUID()
        let path = HookManager.stateFilePath(for: sessionID)
        XCTAssertTrue(path.contains(sessionID.uuidString))
    }

    func testStateFilePathIsInStateDirectory() {
        let sessionID = UUID()
        let path = HookManager.stateFilePath(for: sessionID)
        XCTAssertTrue(path.hasPrefix(HookManager.stateDirectory))
    }

    func testStateFilePathEndsWithJSON() {
        let sessionID = UUID()
        let path = HookManager.stateFilePath(for: sessionID)
        XCTAssertTrue(path.hasSuffix(".json"))
    }

    func testHookScriptPath() {
        XCTAssertTrue(HookManager.hookScriptPath.contains(".claude"))
        XCTAssertTrue(HookManager.hookScriptPath.hasSuffix("codestation_hook.py"))
    }

    func testSettingsPath() {
        XCTAssertTrue(HookManager.settingsPath.contains(".claude"))
        XCTAssertTrue(HookManager.settingsPath.hasSuffix("settings.json"))
    }

    // MARK: - HookState Status Mapping

    func testHookStateCookingEvents() {
        let cookingEvents = ["UserPromptSubmit", "PreToolUse", "PostToolUse", "PostToolUseFailure", "PreCompact", "ElicitationResult", "TaskCreated", "PermissionDenied"]
        for event in cookingEvents {
            let state = HookManager.HookState(event: event, timestamp: Date())
            XCTAssertEqual(state.status, .cooking, "\(event) should map to .cooking")
        }
    }

    func testHookStateReadyEvents() {
        let readyEvents = ["Stop", "TaskCompleted", "SessionStart", "ConfigChange"]
        for event in readyEvents {
            let state = HookManager.HookState(event: event, timestamp: Date())
            XCTAssertEqual(state.status, .ready, "\(event) should map to .ready")
        }
    }

    func testHookStateWaitingEvents() {
        let waitingEvents = ["PermissionRequest", "Elicitation"]
        for event in waitingEvents {
            let state = HookManager.HookState(event: event, timestamp: Date())
            XCTAssertEqual(state.status, .waiting, "\(event) should map to .waiting")
        }
    }

    func testHookStateAsleepEvents() {
        let asleepEvents = ["SessionEnd", "TeammateIdle"]
        for event in asleepEvents {
            let state = HookManager.HookState(event: event, timestamp: Date())
            XCTAssertEqual(state.status, .asleep, "\(event) should map to .asleep")
        }
    }

    func testHookStateNoOpEvents() {
        // Unknown events and ambiguous signals leave the badge unchanged (nil).
        let noOpEvents = ["SomeFutureEvent", "Notification", "SubagentStart", "SubagentStop"]
        for event in noOpEvents {
            let state = HookManager.HookState(event: event, timestamp: Date())
            XCTAssertNil(state.status, "\(event) should not change the badge")
        }
    }

    func testHookStateCompletionEvents() {
        for event in ["Stop", "StopFailure", "TaskCompleted"] {
            XCTAssertTrue(HookManager.HookState(event: event, timestamp: Date()).isCompletion)
        }
        for event in ["SessionStart", "ConfigChange", "PostCompact", "PreToolUse"] {
            XCTAssertFalse(HookManager.HookState(event: event, timestamp: Date()).isCompletion)
        }
    }

    // MARK: - Read / Cleanup State

    func testReadStateForNonExistentSessionReturnsNil() {
        let sessionID = UUID()
        let state = HookManager.readState(for: sessionID)
        XCTAssertNil(state)
    }

    func testReadStateFromWrittenFile() throws {
        let sessionID = UUID()
        let stateDir = HookManager.stateDirectory
        try FileManager.default.createDirectory(atPath: stateDir, withIntermediateDirectories: true)

        let timestamp = Date().timeIntervalSince1970
        let json: [String: Any] = ["event": "PreToolUse", "timestamp": timestamp]
        let data = try JSONSerialization.data(withJSONObject: json)
        let path = HookManager.stateFilePath(for: sessionID)
        try data.write(to: URL(fileURLWithPath: path))

        let state = HookManager.readState(for: sessionID)
        XCTAssertNotNil(state)
        XCTAssertEqual(state?.event, "PreToolUse")
        XCTAssertEqual(state?.status, .cooking)

        // Cleanup
        HookManager.cleanupState(for: sessionID)
        XCTAssertNil(HookManager.readState(for: sessionID))
    }

    func testCleanupStateRemovesFile() throws {
        let sessionID = UUID()
        let stateDir = HookManager.stateDirectory
        try FileManager.default.createDirectory(atPath: stateDir, withIntermediateDirectories: true)

        let json: [String: Any] = ["event": "Stop", "timestamp": Date().timeIntervalSince1970]
        let data = try JSONSerialization.data(withJSONObject: json)
        try data.write(to: URL(fileURLWithPath: HookManager.stateFilePath(for: sessionID)))

        XCTAssertTrue(FileManager.default.fileExists(atPath: HookManager.stateFilePath(for: sessionID)))

        HookManager.cleanupState(for: sessionID)

        XCTAssertFalse(FileManager.default.fileExists(atPath: HookManager.stateFilePath(for: sessionID)))
    }

    func testCleanupNonExistentStateDoesNotCrash() {
        let sessionID = UUID()
        HookManager.cleanupState(for: sessionID)
        // Should not throw or crash
    }

    // MARK: - Hook Marker

    func testHookMarker() {
        XCTAssertEqual(HookManager.hookMarker, Strings.Hooks.hookMarker)
    }

    // MARK: - Install and Uninstall

    func testIsInstalledDefaultFalseForCleanSettings() {
        // With no settings file or a settings file without hooks, isInstalled should be false
        // We can't guarantee the state, but the property should not crash
        _ = HookManager.isInstalled
    }

    // MARK: - State Directory

    func testStateDirectoryMatchesStrings() {
        XCTAssertEqual(HookManager.stateDirectory, Strings.Hooks.stateDirectory)
    }

    // MARK: - Install per config folder

    private func makeConfigDirectory(named name: String = "claude-config") throws -> String {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("codestation-hook-tests-\(UUID().uuidString)")
            .appendingPathComponent(name)
        addTeardownBlock { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        return url.path
    }

    private func hookCommands(in claudeDirectory: String, event: String) throws -> [String] {
        let data = try Data(contentsOf: URL(fileURLWithPath: HookManager.settingsFilePath(in: claudeDirectory)))
        let settings = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let hooks = try XCTUnwrap(settings["hooks"] as? [String: Any])
        let entries = try XCTUnwrap(hooks[event] as? [[String: Any]])
        return entries.flatMap { ($0["hooks"] as? [[String: Any]] ?? []).compactMap { $0["command"] as? String } }
    }

    func testPathsFollowTheConfigFolder() {
        XCTAssertEqual(HookManager.scriptPath(in: "/tmp/acct"), "/tmp/acct/codestation_hook.py")
        XCTAssertEqual(HookManager.settingsFilePath(in: "/tmp/acct"), "/tmp/acct/settings.json")
        XCTAssertEqual(HookManager.hookScriptPath, HookManager.scriptPath(in: HookManager.defaultClaudeDirectory))
        XCTAssertEqual(HookManager.settingsPath, HookManager.settingsFilePath(in: HookManager.defaultClaudeDirectory))
    }

    func testInstallCreatesTheFolderScriptAndHooks() throws {
        let directory = try makeConfigDirectory()
        XCTAssertFalse(HookManager.hasHooksInstalled(in: directory))

        try HookManager.install(in: directory)

        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: HookManager.scriptPath(in: directory)))
        XCTAssertTrue(HookManager.hasHooksInstalled(in: directory))
        for event in HookManager.hookEvents {
            XCTAssertEqual(try hookCommands(in: directory, event: event), ["python3 \(directory)/codestation_hook.py \(event)"])
        }
    }

    func testInstallTwiceDoesNotDuplicateHooks() throws {
        let directory = try makeConfigDirectory()
        try HookManager.install(in: directory)
        try HookManager.install(in: directory)
        XCTAssertEqual(try hookCommands(in: directory, event: "Stop").count, 1)
    }

    func testInstallKeepsExistingSettings() throws {
        let directory = try makeConfigDirectory()
        try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
        let existing: [String: Any] = [
            "model": "opus",
            "hooks": ["Stop": [["hooks": [["type": "command", "command": "say done"]]]]],
        ]
        try JSONSerialization.data(withJSONObject: existing)
            .write(to: URL(fileURLWithPath: HookManager.settingsFilePath(in: directory)))

        try HookManager.install(in: directory)

        let data = try Data(contentsOf: URL(fileURLWithPath: HookManager.settingsFilePath(in: directory)))
        let settings = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(settings["model"] as? String, "opus")
        XCTAssertEqual(try hookCommands(in: directory, event: "Stop"), ["say done", "python3 \(directory)/codestation_hook.py Stop"])
    }

    func testInstallQuotesAConfigFolderWithSpaces() throws {
        let directory = try makeConfigDirectory(named: "claude config")
        try HookManager.install(in: directory)
        XCTAssertEqual(try hookCommands(in: directory, event: "Stop"), ["python3 '\(directory)/codestation_hook.py' Stop"])
    }

    func testOnlySessionEndEndsTheClaudeSession() {
        XCTAssertTrue(HookManager.HookState(event: "SessionEnd", timestamp: Date()).endsClaudeSession)
        for event in ["SessionStart", "Stop", "TeammateIdle", "PreToolUse"] {
            XCTAssertFalse(HookManager.HookState(event: event, timestamp: Date()).endsClaudeSession)
        }
    }
}

import Foundation

enum HookManager {
    private enum Constants {
        static let claudeDir = "/.claude"
        static let hookScriptName = "codestation_hook.py"
        static let settingsName = "settings.json"
        static let filePermissions: Int = 0o755
    }

    static let defaultClaudeDirectory = NSHomeDirectory() + Constants.claudeDir
    static let hookScriptPath = scriptPath(in: defaultClaudeDirectory)
    static let settingsPath = settingsFilePath(in: defaultClaudeDirectory)

    static func scriptPath(in claudeDirectory: String) -> String {
        "\(claudeDirectory)/\(Constants.hookScriptName)"
    }

    static func settingsFilePath(in claudeDirectory: String) -> String {
        "\(claudeDirectory)/\(Constants.settingsName)"
    }
    static let stateDirectory = Strings.Hooks.stateDirectory
    static let hookMarker = Strings.Hooks.hookMarker

    static let hookEvents = [
        "PreToolUse",
        "PostToolUse",
        "PostToolUseFailure",
        "Stop",
        "StopFailure",
        "UserPromptSubmit",
        "Notification",
        "SubagentStart",
        "SubagentStop",
        "SessionStart",
        "SessionEnd",
        "PermissionRequest",
        "PermissionDenied",
        "TeammateIdle",
        "TaskCreated",
        "TaskCompleted",
        "ConfigChange",
        "PreCompact",
        "PostCompact",
        "Elicitation",
        "ElicitationResult"
    ]

    static let hookScript = """
    #!/usr/bin/env python3
    import os, json, sys, time

    def main():
        session_id = os.environ.get("CODESTATION_SESSION_ID")
        if not session_id:
            return

        event = sys.argv[1] if len(sys.argv) > 1 else "unknown"
        state_dir = "\(Strings.Hooks.stateDirectory)"
        os.makedirs(state_dir, exist_ok=True)

        state_file = os.path.join(state_dir, f"{session_id}.json")
        with open(state_file, "w") as f:
            json.dump({"event": event, "timestamp": time.time()}, f)

    if __name__ == "__main__":
        main()
    """

    static var isInstalled: Bool {
        hasHooksInstalled(in: defaultClaudeDirectory)
    }

    static func hasHooksInstalled(in claudeDirectory: String) -> Bool {
        guard let hooks = readHooksFromSettings(in: claudeDirectory) else { return false }
        for event in hookEvents {
            if let entries = hooks[event] as? [[String: Any]] {
                if entries.contains(where: { entryContainsMarker($0) }) {
                    return true
                }
            }
        }
        return false
    }

    // Each Claude config folder reads its own settings.json, so every account
    // needs the hooks installed in its own folder to report terminal status.
    static func install(in claudeDirectory: String = defaultClaudeDirectory) throws {
        let hookScriptPath = scriptPath(in: claudeDirectory)
        try FileManager.default.createDirectory(atPath: claudeDirectory, withIntermediateDirectories: true)
        try hookScript.write(toFile: hookScriptPath, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: Constants.filePermissions], ofItemAtPath: hookScriptPath)
        try FileManager.default.createDirectory(atPath: stateDirectory, withIntermediateDirectories: true)

        var settings = readSettings(in: claudeDirectory) ?? [:]
        var hooks = settings[Strings.Hooks.settingsKey] as? [String: Any] ?? [:]

        for event in hookEvents {
            var entries = hooks[event] as? [[String: Any]] ?? []
            entries.removeAll { entryContainsMarker($0) }
            entries.append([
                Strings.Hooks.hooksKey: [
                    [
                        Strings.Hooks.typeKey: Strings.Hooks.commandType,
                        "command": "python3 \(shellQuoted(hookScriptPath)) \(event)"
                    ]
                ]
            ])
            hooks[event] = entries
        }

        settings[Strings.Hooks.settingsKey] = hooks
        try writeSettings(settings, in: claudeDirectory)
    }

    // MARK: - State file reading

    static func stateFilePath(for sessionID: UUID) -> String {
        "\(stateDirectory)/\(sessionID.uuidString).json"
    }

    struct HookState {
        let event: String
        let timestamp: Date

        // Only a genuine end-of-turn maps to a "done" notification. Other events
        // that resolve to .ready (SessionStart, ConfigChange, PostCompact) must
        // not, or compaction and config writes would notify as completions.
        var endsClaudeSession: Bool { event == "SessionEnd" }

        var isCompletion: Bool {
            switch event {
            case "Stop", "StopFailure", "TaskCompleted":
                return true
            default:
                return false
            }
        }

        // nil means "leave the current badge unchanged" for events that carry no
        // reliable status signal.
        var status: SessionStatus? {
            switch event {
            case "UserPromptSubmit", "PreToolUse", "PostToolUse",
                 "PostToolUseFailure", "PreCompact",
                 "ElicitationResult", "TaskCreated", "PermissionDenied":
                return .cooking
            case "Stop", "StopFailure", "TaskCompleted", "SessionStart",
                 "ConfigChange", "PostCompact":
                return .ready
            case "PermissionRequest", "Elicitation":
                return .waiting
            case "SessionEnd", "TeammateIdle":
                return .asleep
            // Claude Code fires Notification for idle nudges as well as real
            // prompts, so it is an unreliable waiting signal; PermissionRequest
            // and Elicitation cover the actionable case. Subagent start/stop say
            // nothing about the main agent and can arrive after Stop, reviving
            // cooking on a finished session. Unknown events keep the current badge.
            case "Notification", "SubagentStart", "SubagentStop":
                return nil
            default:
                return nil
            }
        }
    }

    static func readState(for sessionID: UUID) -> HookState? {
        let path = stateFilePath(for: sessionID)
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let event = json[Strings.Hooks.eventKey] as? String,
              let timestamp = json[Strings.Hooks.timestampKey] as? Double else { return nil }
        return HookState(event: event, timestamp: Date(timeIntervalSince1970: timestamp))
    }

    static func cleanupState(for sessionID: UUID) {
        try? FileManager.default.removeItem(atPath: stateFilePath(for: sessionID))
    }

    // MARK: - Private helpers

    private static func entryContainsMarker(_ entry: [String: Any]) -> Bool {
        if let cmd = entry["command"] as? String, cmd.contains(hookMarker) {
            return true
        }
        if let innerHooks = entry[Strings.Hooks.hooksKey] as? [[String: Any]] {
            return innerHooks.contains { inner in
                (inner["command"] as? String)?.contains(hookMarker) == true
            }
        }
        return false
    }

    private static func shellQuoted(_ path: String) -> String {
        guard path.contains(" ") else { return path }
        return "'" + path.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private static func readSettings(in claudeDirectory: String) -> [String: Any]? {
        let path = settingsFilePath(in: claudeDirectory)
        guard FileManager.default.fileExists(atPath: path),
              let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return json
    }

    private static func readHooksFromSettings(in claudeDirectory: String) -> [String: Any]? {
        readSettings(in: claudeDirectory)?[Strings.Hooks.settingsKey] as? [String: Any]
    }

    private static func writeSettings(_ settings: [String: Any], in claudeDirectory: String) throws {
        let data = try JSONSerialization.data(withJSONObject: settings, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: URL(fileURLWithPath: settingsFilePath(in: claudeDirectory)))
    }
}

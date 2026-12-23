import Foundation

enum ShellUtils {
    static func defaultShell() -> String {
        if let shell = ProcessInfo.processInfo.environment["SHELL"], !shell.isEmpty {
            return shell
        }
        return Strings.Shell.fallbackShell
    }

    static func homeDirectory() -> String {
        return NSHomeDirectory()
    }

    static func shellEnvironment() -> [String] {
        let env = ProcessInfo.processInfo.environment
        return env.map { "\($0.key)=\($0.value)" }
    }

    // The default login leaves an inherited CLAUDE_CONFIG_DIR alone, so a user
    // who sets it in their own shell setup keeps that behavior.
    static func applyAccount(configDirectory: String?, accountFilePath: String, to env: inout [String]) {
        env.removeAll { $0.hasPrefix(Strings.Shell.accountFilePrefix) || $0.hasPrefix(Strings.Shell.accountAppliedPrefix) }
        env.append("\(Strings.Shell.accountFilePrefix)\(accountFilePath)")
        guard let configDirectory else { return }
        env.removeAll { $0.hasPrefix(Strings.Shell.claudeConfigDirPrefix) }
        env.append("\(Strings.Shell.claudeConfigDirPrefix)\(configDirectory)")
        env.append("\(Strings.Shell.accountAppliedPrefix)1")
    }

    // Clears CLAUDE_CONFIG_DIR only when CodeStation set it, for the same reason.
    static let accountHookFunction = """
    __codestation_account() {
      [[ -r "$CODESTATION_ACCOUNT_FILE" ]] || return 0
      local dir=""
      IFS= read -r dir < "$CODESTATION_ACCOUNT_FILE"
      if [[ -n "$dir" ]]; then
        export CLAUDE_CONFIG_DIR="$dir" CODESTATION_ACCOUNT_APPLIED=1
      elif [[ -n "$CODESTATION_ACCOUNT_APPLIED" ]]; then
        unset CLAUDE_CONFIG_DIR CODESTATION_ACCOUNT_APPLIED
      fi
    }
    """

    static func zshRC(realHome: String) -> String {
        """
        # Source user's real rc files
        if [[ -f "\(realHome)/.zshenv" ]]; then source "\(realHome)/.zshenv"; fi
        if [[ -f "\(realHome)/.zprofile" ]]; then source "\(realHome)/.zprofile"; fi
        if [[ -f "\(realHome)/.zshrc" ]]; then source "\(realHome)/.zshrc"; fi
        # OSC 7 directory reporting for CodeStation
        __codestation_osc7() { printf '\\e]7;file://%s%s\\a' "$HOST" "$PWD"; }
        autoload -Uz add-zsh-hook
        add-zsh-hook chpwd __codestation_osc7
        __codestation_osc7
        # Claude account of this terminal's environment
        \(accountHookFunction)
        add-zsh-hook preexec __codestation_account
        __codestation_account
        """
    }

    static let bashRC = """
    # Source user's real rc files
    if [[ -f "$HOME/.bash_profile" ]]; then source "$HOME/.bash_profile";
    elif [[ -f "$HOME/.profile" ]]; then source "$HOME/.profile"; fi
    if [[ -f "$HOME/.bashrc" ]]; then source "$HOME/.bashrc"; fi
    # OSC 7 directory reporting for CodeStation
    __codestation_osc7() { printf '\\e]7;file://%s%s\\a' "$(hostname)" "$PWD"; }
    # Claude account of this terminal's environment
    \(accountHookFunction)
    PROMPT_COMMAND="__codestation_account;__codestation_osc7${PROMPT_COMMAND:+;$PROMPT_COMMAND}"
    __codestation_osc7
    __codestation_account
    """
}

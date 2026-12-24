import Foundation

enum Strings {
    // MARK: - App
    enum App {
        static let name = "CodeStation"
        static let zoomIn = "Zoom In"
        static let zoomOut = "Zoom Out"
        static let actualSize = "Actual Size"
        static let viewMenu = "View"
    }

    // MARK: - Environments
    enum Environments {
        static let defaultName = "Environment"
        static func newName(_ count: Int) -> String { return "Environment \(count)" }
        static let noEnvironments = "No environments"
        static let selectEnvironment = "Select an environment"
        static let createEnvironment = "Create Environment"
        static let newEnvironment = "New Environment"
        static let rename = "Rename"
        static let delete = "Delete"
        static let environmentNamePlaceholder = "Environment name"
        static let create = "Create"
        static let star = "Star"
        static let unstar = "Unstar"
        static let newFolder = "New Folder"
        static let folderDefaultName = "Folder"
        static func newFolderName(_ count: Int) -> String { return "Folder \(count)" }
        static let renameFolder = "Rename Folder"
        static let deleteFolder = "Delete Folder"
        static let folderNamePlaceholder = "Folder name"
        static let moveOutOfFolder = "Move out of folder"
        static let add = "Add"
    }

    // MARK: - Accounts
    enum Accounts {
        static let sectionTitle = "Accounts"
        static let defaultName = "Default"
        static let description = "Each account is a separate Claude login. Terminals in an account's group start Claude with that login."
        static let showGroup = "Show group"
        static let namePlaceholder = "Account name"
        static let directoryPlaceholder = "Config folder"
        static let chooseDirectory = "Choose…"
        static let chooseDirectoryPanelTitle = "Choose the Claude Config Folder"
        static let addAccount = "Add Account"
        static let removeAccount = "Remove Account"
        static let defaultDirectoryCaption = "Your normal Claude login"
        static let directoryUnavailable = "Another account already uses this folder."
        static let loginHint = "Log in opens your browser. Sign in there with the Claude account this group should use. If the browser is already signed in to another Claude account, sign out of claude.ai there first."
        static let logIn = "Log in"
        static let logInAgain = "Log in again"
        static let cancelLogin = "Cancel"
        static let loginWaiting = "Finish the login in your browser…"
        static let checkingLogin = "Checking login…"
        static let loginUnknown = "Could not check the login. Is Claude Code installed?"
        static let notLoggedIn = "Not logged in"
        static let loggedIn = "Logged in"
        static let statusSeparator = " · "
        static let removeBlockedHint = "Exit Claude in this account's terminals to remove it."
        static let renameGroup = "Rename Group"
        static let moveToAccount = "Move to Account"
        static let moveBlockedTitle = "Claude Is Still Running"
        static func environmentMoveBlocked(_ name: String) -> String {
            "\"\(name)\" has a Claude session running on its current account. Exit Claude in its terminals, then move it."
        }
        static func folderMoveBlocked(_ name: String) -> String {
            "An environment in \"\(name)\" has a Claude session running on its current account. Exit Claude in its terminals, then move the folder."
        }
        static let ok = "OK"
        static let directoryPrefix = ".claude-"
        static let fallbackDirectorySuffix = "account"
    }

    // MARK: - Terminals
    enum Terminals {
        static func defaultTitle(_ index: Int) -> String { return "Terminal \(index + 1)" }
        static func sessionCount(_ count: Int, max: Int) -> String { return "\(count)/\(max)" }
        static let noTerminals = "No terminals open"
        static let openTerminal = "Open Terminal"
        static let newTerminal = "New Terminal"
        static let addTerminal = "Add terminal"
        static let closeTerminal = "Close terminal"
        static let closeTerminalTitle = "Close Terminal"
        static let cancel = "Cancel"
        static let close = "Close"
        static func closeConfirmation(_ title: String) -> String {
            "Are you sure you want to close \"\(title)\" terminal? The running process will be terminated and all history on this terminal will be lost."
        }
        static let titlePlaceholder = "Title"
        static let descriptionPlaceholder = "Description"
        static let namePlaceholder = "Name"
        static let dontShowAgain = "Don't show again"
    }

    // MARK: - Status
    enum Status {
        static let cooking = "Cooking"
        static let ready = "Ready"
        static let asleep = "Asleep"
        static let waiting = "Waiting"
        static let cookingEmoji = "♨️"
        static let readyEmoji = "🟢"
        static let asleepEmoji = "🌙"
        static let waitingEmoji = "🟠"
    }

    // MARK: - Persistence
    enum Persistence {
        static let appSupportDir = "CodeStation"
        static let filename = "environments.json"
        static let testRunEnvVar = "XCTestConfigurationFilePath"
        static let testStoreDirPrefix = "CodeStationTestStore-"
        static let saveFailed = "EnvironmentStore: save failed:"
        static let loadFailed = "EnvironmentStore: load failed:"
    }

    // MARK: - Shell
    enum Shell {
        static let fallbackShell = "/bin/zsh"
        static let termValue = "xterm-256color"
        static let colorTermValue = "truecolor"
        static let loginFlag = "-l"
        static let sessionEnvVar = "CODESTATION_SESSION_ID"
        static let termPrefix = "TERM="
        static let colorTermPrefix = "COLORTERM="
        static let zdotdirPrefix = "ZDOTDIR="
        static let bashEnvPrefix = "BASH_ENV="
        static let envPrefix = "ENV="
        static let zshSuffix = "/zsh"
        static let osc7TmpDir = "codestation_rc"
        static let zshrcFilename = ".zshrc"
        static let bashrcFilename = ".bashrc_codestation"
        static let accountTmpDir = "codestation_accounts"
        static let accountFilePrefix = "CODESTATION_ACCOUNT_FILE="
        static let accountAppliedPrefix = "CODESTATION_ACCOUNT_APPLIED="
        static let claudeConfigDirPrefix = "CLAUDE_CONFIG_DIR="
        static let claudeConfigDirKey = "CLAUDE_CONFIG_DIR"
    }

    // MARK: - SF Symbols
    enum Icons {
        static let plus = "plus"
        static let plusCircle = "plus.circle"
        static let plusCircleFill = "plus.circle.fill"
        static let xmark = "xmark"
        static let magnifyingGlass = "magnifyingglass"
        static let chevronUp = "chevron.up"
        static let terminal = "terminal"
        static let grid = "square.grid.2x2"
        static let gear = "gearshape"
        static let star = "star"
        static let starFill = "star.fill"
        static let folder = "folder"
        static let account = "person.crop.circle"
        static let trash = "trash"
        static let chevronRight = "chevron.right"
        static let chevronDown = "chevron.down"
    }

    // MARK: - Settings
    enum Settings {
        static let windowTitle = "Accounts and Settings"
        static let windowID = "settings"
        static let notifyWhen = "Notify when"
        static let soundSection = "Sound"
        static let keyboardShortcuts = "Shortcuts"
        static let colorPreferences = "Color Preferences"
        static let backup = "Backup"
        static let accounts = "Accounts"
        static let themes = "Themes"
        static let help = "Help"
        static let helpMessage = "If you're getting a \"UserPromptSubmit operation blocked by hook\" message, it might mean your .claude folder or files got corrupted. You need to reinstall the CodeStation Hook."
        static let reinstallHook = "Reinstall Hook"
        static let hookReinstalled = "Hook reinstalled successfully."
        static let hookReinstallFailed = "Failed to reinstall hook."
    }

    // MARK: - Notifications
    enum Notifications {
        static let sectionTitle = "Notifications"
        static let enableToggle = "Show Notifications"
        static let whenDoneToggle = "When done"
        static let whenWaitingToggle = "When waiting"
        static let doneTitle = "Task Complete"
        static func doneBody(_ sessionTitle: String) -> String { return "\(sessionTitle) terminal is ready" }
        static let waitingTitle = "Action Required"
        static func waitingBody(_ sessionTitle: String) -> String { return "\(sessionTitle) terminal is waiting for input" }
        static let makeSoundToggle = "Make Sound"
        static let soundPicker = "Sound"
    }

    // MARK: - Custom Prompts
    enum CustomPrompts {
        static let sectionTitle = "Custom Prompts"
        static let addPrompt = "Add Prompt"
        static let editPrompt = "Edit Prompt"
        static let deletePrompt = "Delete"
        static let titlePlaceholder = "Button title"
        static let promptPlaceholder = "Prompt text to send..."
        static let colorLabel = "Color"
        static let noPrompts = "No custom prompts yet"
        static let promptLabel = "Prompt"
        static let buttonsLabel = "Buttons"
        static let duplicateName = "A prompt with this name already exists"
        static let duplicatePrompt = "Duplicate"
        static let reorderHint = "Drag to reorder"
    }

    // MARK: - Color Preferences
    enum ColorPreferences {
        static let sectionTitle = "Color Preferences"
        static let starSectionTitle = "Environment Star Color"
        static let starDescription = "Choose the color used for the star icon on starred environments in the sidebar."
        static let previewName = "Starred environment"
    }

    // MARK: - Search
    enum Search {
        static let findMenu = "Find…"
        static let findNextMenu = "Find Next"
        static let findPreviousMenu = "Find Previous"
        static let placeholder = "Find"
        static let previous = "Previous match"
        static let next = "Next match"
        static let close = "Close search"
        static let noResults = "No results"
        static func position(_ current: Int, of count: Int) -> String { "\(current) of \(count)" }
        static func count(_ count: Int) -> String { count == 1 ? "1 result" : "\(count) results" }
    }

    // MARK: - Themes
    enum Themes {
        static let sectionTitle = "Themes"
        static let lightSection = "Light"
        static let darkSection = "Dark"
        static let barStyleTitle = "Top bar and sidebar"
        static let liquidGlass = "Liquid glass"
        static let solid = "Solid"
        static let opacityTitle = "Opacity"
        static func opacityValue(_ percent: Double) -> String { "\(Int(percent))%" }
        static let terminalBackgroundTitle = "Terminal background"
        static let terminalLight = "Light"
        static let terminalDark = "Dark"
        static let terminalUseTheme = "Use theme's"
        static let terminalCustom = "Custom"
        static let terminalBackgroundColor = "Background color"
        static let terminalTextColor = "Text color"
        static let terminalTextAutomatic = "Automatic"
        static let terminalFontTitle = "Terminal font"
        static let recentColorsTitle = "Recent colors"
        static let useAsBackground = "Use as background"
        static let useAsTextColor = "Use as text color"
        static func recentColorLabel(_ hex: String) -> String { "Recent color \(hex)" }
        static let previewTitle = "Preview"
        static let previewPath = "~/Projects/app"
        static let previewPrompt = " $ "
        static let previewCommand = "claude"
        static let previewOutput = "Welcome back! What are we building today?"
        static let previewPassed = "✓ 42 tests passed"
        static let previewFailed = "✗ 1 test failed"
        static let icon = "circle.lefthalf.filled"
        static let systemDarkDefaultsKey = "AppleInterfaceStyle"
        static let systemDarkDefaultsValue = "Dark"
    }

    // MARK: - Backup
    enum Backup {
        static let sectionTitle = "Backup"
        static let description = "Save all your settings (environments, terminals and their layout, folders, accounts, custom prompts, and notification preferences) to a file, or restore them from a previous backup. Use this to carry your setup across reinstalls or app updates."
        static let exportButton = "Export Settings Backup"
        static let importButton = "Import Settings Backup"
        static let exportPanelTitle = "Export CodeStation Backup"
        static let importPanelTitle = "Import CodeStation Backup"
        static func defaultFilename(_ dateStamp: String) -> String { return "CodeStation-Backup-\(dateStamp).json" }
        static let exportSucceeded = "Backup exported successfully."
        static let exportFailed = "Could not export backup."
        static let importSucceeded = "Backup imported successfully."
        static let importFailed = "Could not import backup. The file may be invalid or corrupted."
        static let importConfirmTitle = "Import Settings Backup?"
        static let importConfirmMessage = "This replaces your current environments, terminals, folders, and settings with the contents of the backup. Open terminals will be closed. This cannot be undone."
        static let importConfirmButton = "Import"
    }

    // MARK: - Navigation
    enum Navigation {
        static func terminalNumber(_ n: Int) -> String { return "Terminal \(n)" }
        static let previousTerminal = "Previous Terminal"
        static let nextTerminal = "Next Terminal"
        static let previousEnvironment = "Previous Environment"
        static let nextEnvironment = "Next Environment"
    }

    // MARK: - Hooks
    enum Hooks {
        static let stateDirectory = "/tmp/codestation"
        static let hookMarker = "codestation_hook.py"
        static let settingsKey = "hooks"
        static let commandType = "command"
        static let hooksKey = "hooks"
        static let eventKey = "event"
        static let timestampKey = "timestamp"
        static let typeKey = "type"
    }
}

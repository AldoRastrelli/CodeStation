import Foundation
import AppKit

@Observable
class AppViewModel {
    private enum Constants {
        static let defaultFontSize: CGFloat = 13
        static let minFontSize: CGFloat = 8
        static let maxFontSize: CGFloat = 32
        static let saveDebounceSeconds: TimeInterval = 2.0
        static let notificationName = "CodeStation.directoryChanged"
    }

    var environments: [Environment] = []
    var folders: [Folder] = []
    private(set) var accounts: [Account] = [Account(name: Strings.Accounts.defaultName)]
    var selectedEnvironmentID: UUID? {
        didSet {
            // Leaving an environment defocuses its terminals so a terminal that
            // finished while in the background keeps its notification highlight
            // until the user actively refocuses it on return.
            if let previousID = oldValue, previousID != selectedEnvironmentID {
                boardViewModels[previousID]?.focusedSessionID = nil
            }
            if oldValue != selectedEnvironmentID {
                sidebarContainerSelection = nil
            }
            markActiveTerminalSeen()
        }
    }
    var sidebarContainerSelection: SidebarContainer?
    var blockedMoveMessage: String?
    private(set) var authStatuses: [UUID: ClaudeAuthStatus] = [:]
    private(set) var accountsLoggingIn: Set<UUID> = []
    private var checkedAuthAccountIDs: Set<UUID> = []
    var runClaudeCommand: (_ command: String, _ configDirectory: String?) async -> ClaudeCommandResult = ClaudeAuth.run
    var notificationSettings = NotificationSettings()
    var promptButtons: [PromptButton] = []
    var starColor: String = AppColors.defaultStarColor
    private(set) var themeID: String?
    private(set) var barStyle: BarStyle = .liquidGlass
    private(set) var glassOpacity: Double = BarStyle.defaultGlassOpacity
    private(set) var terminalBackgroundMode: TerminalBackgroundMode = .dark
    private(set) var terminalCustomBackground: String?
    private(set) var terminalTextColor: String?
    private(set) var terminalFontFamily: String?
    private(set) var recentTerminalColors: [String] = []
    var skipCloseConfirmation: Bool = false
    var closeTerminalRequested = false
    var isModalOpen = false
    var showNewEnvironmentAlert = false
    var newEnvironmentName = ""
    var showNewFolderAlert = false
    var newFolderName = ""

    static let defaultFontSize: CGFloat = Constants.defaultFontSize
    static let minFontSize: CGFloat = Constants.minFontSize
    static let maxFontSize: CGFloat = Constants.maxFontSize

    var fontSize: CGFloat = Constants.defaultFontSize

    static let directoryChangedNotification = Notification.Name(Constants.notificationName)

    var boardViewModels: [UUID: BoardViewModel] = [:]

    private var saveWorkItem: DispatchWorkItem?
    private var terminateObserver: Any?
    private var directoryObserver: Any?
    private var didBecomeActiveObserver: Any?

    var selectedEnvironment: Environment? {
        environments.first { $0.id == selectedEnvironmentID }
    }

    var sortedEnvironments: [Environment] {
        environments.sorted { $0.sortOrder < $1.sortOrder }
    }

    var sortedFolders: [Folder] {
        folders.sorted { $0.sortOrder < $1.sortOrder }
    }

    var topLevelEnvironments: [Environment] {
        sortedEnvironments.filter { $0.folderID == nil }
    }

    func environments(in folder: Folder) -> [Environment] {
        sortedEnvironments.filter { $0.folderID == folder.id }
    }

    func isVisibleInSidebar(_ env: Environment) -> Bool {
        let account = account(for: env)
        if account.showsGroup && !account.isExpanded { return false }
        guard let folderID = env.folderID else { return true }
        return folders.first { $0.id == folderID }?.isExpanded ?? true
    }

    // The sidebar List keeps rendering a selected row detached at the bottom
    // once its folder collapses, so the selection handed to the List is
    // dropped while the selected environment is hidden. The environment
    // itself stays selected so its board remains on screen. A selected group
    // or folder header takes over the highlight the same way.
    var sidebarSelectedEnvironmentID: UUID? {
        get {
            guard sidebarContainerSelection == nil,
                  let env = selectedEnvironment, isVisibleInSidebar(env) else { return nil }
            return env.id
        }
        set {
            guard let newValue else {
                if sidebarContainerSelection != nil { return }
                if let env = selectedEnvironment, !isVisibleInSidebar(env) { return }
                selectedEnvironmentID = nil
                return
            }
            sidebarContainerSelection = nil
            selectedEnvironmentID = newValue
        }
    }

    // Flattened order of environments a user can step through, following the
    // sidebar layout: per section, each folder's environments (only when the
    // folder is expanded) then the top-level environments.
    var visibleEnvironmentsInOrder: [Environment] {
        sidebarSections.flatMap { section -> [Environment] in
            if case .group(let id) = section, !account(withID: id).isExpanded { return [] }
            let inFolders = folders(in: section).filter(\.isExpanded).flatMap { environments(in: $0) }
            return inFolders + topLevelEnvironments(in: section)
        }
    }

    // MARK: - Accounts and sidebar sections

    var sortedAccounts: [Account] {
        accounts.sorted { $0.sortOrder < $1.sortOrder }
    }

    var defaultAccount: Account {
        accounts.first(where: \.isDefault) ?? accounts[0]
    }

    var groupedAccounts: [Account] {
        sortedAccounts.filter(\.showsGroup)
    }

    // Accounts whose group is hidden share the ungrouped top of the sidebar,
    // so a single account looks the same with or without its group.
    var sidebarSections: [SidebarSection] {
        [.ungrouped] + groupedAccounts.map { .group($0.id) }
    }

    func account(withID id: UUID?) -> Account {
        accounts.first { $0.id == id } ?? defaultAccount
    }

    func account(for folder: Folder) -> Account {
        account(withID: folder.accountID)
    }

    func account(for env: Environment) -> Account {
        if let folder = folder(withID: env.folderID) {
            return account(for: folder)
        }
        return account(withID: env.accountID)
    }

    func otherAccounts(than account: Account) -> [Account] {
        sortedAccounts.filter { $0.id != account.id }
    }

    func folder(withID id: UUID?) -> Folder? {
        guard let id else { return nil }
        return folders.first { $0.id == id }
    }

    func section(for account: Account) -> SidebarSection {
        account.showsGroup ? .group(account.id) : .ungrouped
    }

    /// Changes whenever a sidebar row appears, disappears or moves.
    var sidebarLayoutSignature: Int {
        var hasher = Hasher()
        for account in sortedAccounts {
            hasher.combine(account.id)
            hasher.combine(account.showsGroup)
            hasher.combine(account.isExpanded)
        }
        for folder in sortedFolders {
            hasher.combine(folder.id)
            hasher.combine(folder.accountID)
            hasher.combine(folder.isExpanded)
        }
        for environment in sortedEnvironments {
            hasher.combine(environment.id)
            hasher.combine(environment.folderID)
            hasher.combine(environment.accountID)
        }
        return hasher.finalize()
    }

    func folders(in section: SidebarSection) -> [Folder] {
        sortedFolders.filter { self.section(for: account(for: $0)) == section }
    }

    func topLevelEnvironments(in section: SidebarSection) -> [Environment] {
        topLevelEnvironments.filter { self.section(for: account(for: $0)) == section }
    }

    func accountConfigDirectory(forEnvironmentID id: UUID) -> String? {
        environment(withID: id).flatMap { account(for: $0).configDirectory }
    }

    func isAvailableConfigDirectory(_ path: String) -> Bool {
        let directory = Account.normalizedConfigDirectory(path)
        return !directory.isEmpty
            && directory != HookManager.defaultClaudeDirectory
            && !accounts.contains { $0.configDirectory == directory }
    }

    @discardableResult
    func addAccount(name: String, configDirectory: String, showsGroup: Bool = true) -> Account? {
        guard isAvailableConfigDirectory(configDirectory) else { return nil }
        let directory = Account.normalizedConfigDirectory(configDirectory)
        let account = Account(
            name: name,
            configDirectory: directory,
            showsGroup: showsGroup,
            sortOrder: (accounts.map(\.sortOrder).max() ?? -1) + 1
        )
        accounts.append(account)
        try? HookManager.install(in: directory)
        scheduleSave()
        return account
    }

    // MARK: - Account logins

    /// Must be called on the main thread: it updates state the views observe.
    @MainActor
    func refreshAuthStatus(for account: Account) async {
        let result = await runClaudeCommand(ClaudeAuth.statusCommand, account.configDirectory)
        checkedAuthAccountIDs.insert(account.id)
        authStatuses[account.id] = ClaudeAuth.parseStatus(result.output)
    }

    @MainActor
    func refreshAuthStatuses() async {
        for account in sortedAccounts {
            await refreshAuthStatus(for: account)
        }
    }

    @MainActor
    func logIn(to account: Account) async {
        guard !accountsLoggingIn.contains(account.id) else { return }
        accountsLoggingIn.insert(account.id)
        _ = await runClaudeCommand(ClaudeAuth.loginCommand, account.configDirectory)
        accountsLoggingIn.remove(account.id)
        await refreshAuthStatus(for: account)
    }

    func authStatusText(for account: Account) -> String {
        if accountsLoggingIn.contains(account.id) { return Strings.Accounts.loginWaiting }
        guard checkedAuthAccountIDs.contains(account.id) else { return Strings.Accounts.checkingLogin }
        return authStatuses[account.id]?.summary ?? Strings.Accounts.loginUnknown
    }

    func isLoggedIn(_ account: Account) -> Bool {
        authStatuses[account.id]?.loggedIn ?? false
    }

    func canRemoveAccount(_ account: Account) -> Bool {
        !account.isDefault && !hasRunningClaudeSession(in: account)
    }

    // Removing an account keeps its folders and environments, handing them to
    // the default login.
    @discardableResult
    func removeAccount(_ account: Account) -> Bool {
        guard canRemoveAccount(account) else { return false }
        let fallback = defaultAccount
        let movedEnvironments = environments.filter { self.account(for: $0).id == account.id }
        let movedFolders = folders.filter { self.account(for: $0).id == account.id }
        for folder in movedFolders { folder.accountID = fallback.id }
        for env in movedEnvironments { env.accountID = fallback.id }
        accounts.removeAll { $0.id == account.id }
        for env in movedEnvironments { boardViewModels[env.id]?.syncAccountFiles() }
        if sidebarContainerSelection == .account(account.id) {
            sidebarContainerSelection = nil
        }
        scheduleSave()
        return true
    }

    func renameAccount(_ account: Account, to newName: String) {
        account.name = newName
        scheduleSave()
    }

    func setShowsGroup(_ account: Account, _ showsGroup: Bool) {
        account.showsGroup = showsGroup
        if !showsGroup, sidebarContainerSelection == .account(account.id) {
            sidebarContainerSelection = nil
        }
        scheduleSave()
    }

    func setAccountExpanded(_ account: Account, expanded: Bool) {
        account.isExpanded = expanded
        scheduleSave()
    }

    func installHooks() throws {
        for account in accounts {
            try HookManager.install(in: account.configDirectory ?? HookManager.defaultClaudeDirectory)
        }
    }

    func toggleContainerSelection(_ container: SidebarContainer) {
        sidebarContainerSelection = sidebarContainerSelection == container ? nil : container
    }

    // New folders and environments land in the selected group or folder.
    // With no header selected they stay in the account the user is working in.
    private var creationTarget: (account: Account, folderID: UUID?) {
        switch sidebarContainerSelection {
        case .folder(let id):
            if let folder = folder(withID: id) {
                return (account(for: folder), folder.id)
            }
        case .account(let id):
            if let account = accounts.first(where: { $0.id == id }) {
                return (account, nil)
            }
        case nil:
            break
        }
        return (selectedEnvironment.map { account(for: $0) } ?? defaultAccount, nil)
    }

    // MARK: - Running Claude sessions

    func hasRunningClaudeSession(_ env: Environment) -> Bool {
        boardViewModels[env.id]?.hasRunningClaudeSession ?? false
    }

    func hasRunningClaudeSession(in folder: Folder) -> Bool {
        environments(in: folder).contains { hasRunningClaudeSession($0) }
    }

    func hasRunningClaudeSession(in account: Account) -> Bool {
        environments.contains { self.account(for: $0).id == account.id && hasRunningClaudeSession($0) }
    }

    // A running Claude session keeps the login it started with, so its
    // environment cannot switch account underneath it.
    private func relocate(_ env: Environment, toFolder folderID: UUID?, account target: Account) -> Bool {
        let accountChanges = account(for: env).id != target.id
        if accountChanges && hasRunningClaudeSession(env) {
            blockedMoveMessage = Strings.Accounts.environmentMoveBlocked(env.name)
            return false
        }
        env.folderID = folderID
        env.accountID = target.id
        if accountChanges {
            boardViewModels[env.id]?.syncAccountFiles()
        }
        return true
    }

    init() {
        loadFromDisk()
        if environments.isEmpty {
            let env = Environment(name: Strings.Environments.defaultName, sortOrder: 0)
            environments.append(env)
            selectedEnvironmentID = env.id
        }

        terminateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.saveNow()
            self?.cleanupAllSessions()
        }

        directoryObserver = NotificationCenter.default.addObserver(
            forName: Self.directoryChangedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.scheduleSave()
        }

        didBecomeActiveObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.markActiveTerminalSeen()
        }
    }

    // Clears the pending notification on the terminal the user is now actively
    // viewing (after an app reactivation or an environment switch).
    private func markActiveTerminalSeen() {
        guard let envID = selectedEnvironmentID,
              let boardVM = boardViewModels[envID] else { return }
        boardVM.markFocusedTerminalSeenIfActive()
    }

    // MARK: - Zoom (per-terminal)

    func zoomIn() {
        focusedTerminalViewModel?.zoomIn()
    }

    func zoomOut() {
        focusedTerminalViewModel?.zoomOut()
    }

    func zoomReset() {
        focusedTerminalViewModel?.zoomReset()
    }

    var canSearchTerminal: Bool {
        focusedTerminalViewModel != nil
    }

    func findInTerminal() {
        focusedTerminalViewModel?.startSearch()
    }

    func findNextInTerminal() {
        focusedTerminalViewModel?.findNext()
    }

    func findPreviousInTerminal() {
        focusedTerminalViewModel?.findPrevious()
    }

    private var focusedTerminalViewModel: TerminalSessionViewModel? {
        guard let envID = selectedEnvironmentID,
              let boardVM = boardViewModels[envID] else { return nil }
        let sessionID = boardVM.focusedSessionID ?? boardVM.sessions.first?.id
        guard let sessionID,
              let session = boardVM.sessions.first(where: { $0.id == sessionID }) else { return nil }
        return boardVM.viewModel(for: session)
    }

    // MARK: - Environment CRUD

    @discardableResult
    func addEnvironment(name: String? = nil) -> Environment {
        let target = creationTarget
        return addEnvironment(name: name, account: target.account, folderID: target.folderID)
    }

    @discardableResult
    private func addEnvironment(name: String?, account: Account, folderID: UUID?) -> Environment {
        let nextOrder = (environments.map(\.sortOrder).max() ?? -1) + 1
        let envName = name ?? Strings.Environments.newName(environments.count + 1)
        let env = Environment(name: envName, sortOrder: nextOrder, folderID: folderID, accountID: account.id)
        environments.append(env)
        selectedEnvironmentID = env.id
        scheduleSave()
        return env
    }

    func removeEnvironment(_ env: Environment) {
        if let boardVM = boardViewModels[env.id] {
            boardVM.cleanupAllSessions()
            boardViewModels.removeValue(forKey: env.id)
        }
        environments.removeAll { $0.id == env.id }

        if selectedEnvironmentID == env.id {
            selectedEnvironmentID = sortedEnvironments.first?.id
        }
        scheduleSave()
    }

    // Reorders environments within a single container (a folder, or the
    // top level of a sidebar section when folderID is nil). sortOrder values
    // stay unique per container, which is all the sidebar ordering relies on.
    func moveEnvironment(from source: IndexSet, to destination: Int, inFolder folderID: UUID? = nil, section: SidebarSection = .ungrouped) {
        var container = folderID.map { id in sortedEnvironments.filter { $0.folderID == id } }
            ?? topLevelEnvironments(in: section)
        container.move(fromOffsets: source, toOffset: destination)
        for (i, env) in container.enumerated() {
            env.sortOrder = i
        }
        scheduleSave()
    }

    // Moves an environment into a folder (or out to the top level of its own
    // account when folderID is nil), placing it at the end of the destination
    // container. Returns false when a running Claude session blocks the move.
    @discardableResult
    func moveEnvironment(_ env: Environment, toFolder folderID: UUID?) -> Bool {
        guard env.folderID != folderID else { return true }
        let target = folder(withID: folderID).map { account(for: $0) } ?? account(for: env)
        guard relocate(env, toFolder: folderID, account: target) else { return false }
        placeLast(env)
        return true
    }

    @discardableResult
    func moveEnvironment(_ env: Environment, toAccount target: Account) -> Bool {
        guard env.folderID != nil || account(for: env).id != target.id else { return true }
        guard relocate(env, toFolder: nil, account: target) else { return false }
        placeLast(env)
        return true
    }

    private func placeLast(_ env: Environment) {
        let siblings = environments.filter { $0.folderID == env.folderID && $0.id != env.id }
        env.sortOrder = (siblings.map(\.sortOrder).max() ?? -1) + 1
        scheduleSave()
    }

    func renameEnvironment(_ env: Environment, to newName: String) {
        env.name = newName
        scheduleSave()
    }

    func toggleStar(_ env: Environment) {
        env.isStarred.toggle()
        scheduleSave()
    }

    func setStarColor(_ color: String) {
        guard starColor != color else { return }
        starColor = color
        scheduleSave()
    }

    // MARK: - Themes

    var theme: AppTheme {
        AppTheme.resolve(id: themeID, systemIsDark: Self.systemIsDark())
    }

    var themeAppearance: ThemeAppearance {
        ThemeAppearance(theme: theme, barStyle: barStyle, glassOpacity: glassOpacity)
    }

    var terminalPalette: TerminalPalette {
        TerminalPalette.palette(
            mode: terminalBackgroundMode,
            theme: theme,
            customBackground: terminalCustomBackground,
            textColor: terminalTextColor
        )
    }

    // Read from the user defaults because the app's own appearance is forced
    // to the theme's and no longer says what the system is set to.
    static func systemIsDark(
        interfaceStyle: String? = UserDefaults.standard.string(forKey: Strings.Themes.systemDarkDefaultsKey)
    ) -> Bool {
        interfaceStyle == Strings.Themes.systemDarkDefaultsValue
    }

    func setTheme(_ theme: AppTheme) {
        guard themeID != theme.id else { return }
        themeID = theme.id
        applyTerminalPalette()
        scheduleSave()
    }

    // Liquid glass comes back at the opacity the user last picked for it.
    func setBarStyle(_ style: BarStyle) {
        guard barStyle != style else { return }
        barStyle = style
        scheduleSave()
    }

    /// What the opacity slider shows: solid sits at its top end.
    var barOpacityPercent: Double {
        barStyle == .solid ? BarStyle.solidOpacity : glassOpacity
    }

    // The slider and the style are one control: dragging to the top picks
    // solid, anything below picks liquid glass.
    func setBarOpacityPercent(_ percent: Double) {
        let clamped = BarStyle.clampedOpacity(percent)
        guard clamped != barOpacityPercent else { return }
        if clamped >= BarStyle.solidOpacity {
            barStyle = .solid
        } else {
            glassOpacity = clamped
            barStyle = .liquidGlass
        }
        scheduleSave()
    }

    // Custom starts from the color already on screen, so picking it changes
    // nothing until the user picks a color.
    func setTerminalBackgroundMode(_ mode: TerminalBackgroundMode) {
        guard terminalBackgroundMode != mode else { return }
        if mode == .custom, terminalCustomBackground == nil {
            terminalCustomBackground = AppColors.normalizedHex(terminalPalette.background)
        }
        terminalBackgroundMode = mode
        applyTerminalPalette()
        scheduleSave()
    }

    func setTerminalCustomBackground(_ hex: String) {
        guard let color = AppColors.normalizedHex(hex) else { return }
        guard terminalCustomBackground != color || terminalBackgroundMode != .custom else { return }
        terminalCustomBackground = color
        terminalBackgroundMode = .custom
        applyTerminalPalette()
        scheduleSave()
    }

    /// nil goes back to the text color of the background in use.
    func setTerminalTextColor(_ hex: String?) {
        let color = hex.flatMap(AppColors.normalizedHex)
        guard hex == nil || color != nil, terminalTextColor != color else { return }
        terminalTextColor = color
        applyTerminalPalette()
        scheduleSave()
    }

    /// nil or the default family both mean the default font.
    func setTerminalFontFamily(_ family: String?) {
        let picked = family == TerminalFont.defaultFamily ? nil : family
        guard terminalFontFamily != picked else { return }
        terminalFontFamily = picked
        applyTerminalFont()
        scheduleSave()
    }

    func rememberTerminalColor(_ hex: String) {
        guard let color = AppColors.normalizedHex(hex), recentTerminalColors.first != color else { return }
        recentTerminalColors = Array(
            ([color] + recentTerminalColors.filter { $0 != color }).prefix(TerminalPalette.recentColorsLimit)
        )
        scheduleSave()
    }

    func applyTerminalPalette() {
        for boardVM in boardViewModels.values {
            boardVM.applyTerminalPalette()
        }
    }

    func applyTerminalFont() {
        for boardVM in boardViewModels.values {
            boardVM.applyTerminalFont()
        }
    }

    // MARK: - Custom Prompt Buttons

    func movePromptButton(id: UUID, before targetID: UUID?) {
        guard let sourceIndex = promptButtons.firstIndex(where: { $0.id == id }) else { return }
        let button = promptButtons.remove(at: sourceIndex)
        if let targetID, let targetIndex = promptButtons.firstIndex(where: { $0.id == targetID }) {
            promptButtons.insert(button, at: targetIndex)
        } else {
            promptButtons.append(button)
        }
        scheduleSave()
    }

    @discardableResult
    func handlePromptButtonDrop(_ items: [String], before target: PromptButton?) -> Bool {
        guard let idString = items.first,
              let id = UUID(uuidString: idString),
              promptButtons.contains(where: { $0.id == id }),
              id != target?.id else { return false }
        movePromptButton(id: id, before: target?.id)
        return true
    }

    // MARK: - Folder CRUD

    @discardableResult
    func addFolder(name: String? = nil) -> Folder {
        let nextOrder = (folders.map(\.sortOrder).max() ?? -1) + 1
        let folderName = name ?? Strings.Environments.newFolderName(folders.count + 1)
        let folder = Folder(name: folderName, sortOrder: nextOrder, accountID: creationTarget.account.id)
        folders.append(folder)
        scheduleSave()
        return folder
    }

    // Deleting a folder keeps its environments, moving them back to the top
    // level of the folder's account.
    func removeFolder(_ folder: Folder) {
        let account = account(for: folder)
        for env in environments where env.folderID == folder.id {
            env.accountID = account.id
            env.folderID = nil
        }
        folders.removeAll { $0.id == folder.id }
        if sidebarContainerSelection == .folder(folder.id) {
            sidebarContainerSelection = nil
        }
        scheduleSave()
    }

    // Returns false when one of the folder's environments has a running
    // Claude session, which would stay on the old account.
    @discardableResult
    func moveFolder(_ folder: Folder, toAccount target: Account) -> Bool {
        guard account(for: folder).id != target.id else { return true }
        if hasRunningClaudeSession(in: folder) {
            blockedMoveMessage = Strings.Accounts.folderMoveBlocked(folder.name)
            return false
        }
        folder.accountID = target.id
        folder.sortOrder = (folders.filter { $0.id != folder.id }.map(\.sortOrder).max() ?? -1) + 1
        for env in environments(in: folder) {
            env.accountID = target.id
            boardViewModels[env.id]?.syncAccountFiles()
        }
        scheduleSave()
        return true
    }

    func renameFolder(_ folder: Folder, to newName: String) {
        folder.name = newName
        scheduleSave()
    }

    func setFolderExpanded(_ folder: Folder, expanded: Bool) {
        folder.isExpanded = expanded
        scheduleSave()
    }

    func moveFolder(from source: IndexSet, to destination: Int, in section: SidebarSection = .ungrouped) {
        var sorted = folders(in: section)
        sorted.move(fromOffsets: source, toOffset: destination)
        for (i, folder) in sorted.enumerated() {
            folder.sortOrder = i
        }
        scheduleSave()
    }

    // Reorders/moves an environment so it lands immediately before `target`,
    // adopting the target's container. Used for row-to-row drops. Reordering
    // among top-level rows of one section keeps the dragged row's account, so
    // the shared ungrouped list never switches a login by accident.
    @discardableResult
    func moveEnvironment(_ dragged: Environment, before target: Environment) -> Bool {
        guard dragged.id != target.id else { return true }
        let targetAccount = account(for: target)
        let targetSection = section(for: targetAccount)
        let staysInSection = target.folderID == nil && section(for: account(for: dragged)) == targetSection
        let newAccount = staysInSection ? account(for: dragged) : targetAccount
        guard relocate(dragged, toFolder: target.folderID, account: newAccount) else { return false }
        var container = (target.folderID.map { id in sortedEnvironments.filter { $0.folderID == id } }
            ?? topLevelEnvironments(in: targetSection)).filter { $0.id != dragged.id }
        let targetIndex = container.firstIndex { $0.id == target.id } ?? container.count
        container.insert(dragged, at: targetIndex)
        for (i, env) in container.enumerated() {
            env.sortOrder = i
        }
        scheduleSave()
        return true
    }

    func environment(withID id: UUID) -> Environment? {
        environments.first { $0.id == id }
    }

    // MARK: - Drag & Drop

    private func draggedEnvironment(from items: [String]) -> Environment? {
        guard let first = items.first, let id = UUID(uuidString: first) else { return nil }
        return environment(withID: id)
    }

    @discardableResult
    func handleEnvironmentDrop(_ items: [String], before target: Environment) -> Bool {
        guard let dragged = draggedEnvironment(from: items) else { return false }
        return moveEnvironment(dragged, before: target)
    }

    @discardableResult
    func handleEnvironmentDrop(_ items: [String], toFolder folderID: UUID?) -> Bool {
        guard let dragged = draggedEnvironment(from: items) else { return false }
        return moveEnvironment(dragged, toFolder: folderID)
    }

    @discardableResult
    func handleEnvironmentDrop(_ items: [String], toAccount account: Account) -> Bool {
        guard let dragged = draggedEnvironment(from: items) else { return false }
        return moveEnvironment(dragged, toAccount: account)
    }

    // MARK: - Board ViewModels

    func boardViewModel(for env: Environment) -> BoardViewModel {
        if let boardVM = boardViewModels[env.id] {
            boardVM.environmentID = env.id
            return boardVM
        }
        let boardVM = makeBoardViewModel(environmentID: env.id)
        boardViewModels[env.id] = boardVM
        return boardVM
    }

    // Builds a board view model wired to this app view model's state and
    // callbacks. Shared by on-demand creation and snapshot restore.
    private func makeBoardViewModel(environmentID: UUID) -> BoardViewModel {
        let boardVM = BoardViewModel()
        boardVM.environmentID = environmentID
        boardVM.isBoardActive = { [weak self] in NSApp.isActive && self?.selectedEnvironmentID == environmentID }
        boardVM.getNotificationSettings = { [weak self] in self?.notificationSettings }
        boardVM.getPromptButtons = { [weak self] in self?.promptButtons ?? [] }
        boardVM.getAccountConfigDirectory = { [weak self] in
            self?.accountConfigDirectory(forEnvironmentID: environmentID)
        }
        boardVM.getTerminalPalette = { [weak self] in self?.terminalPalette }
        boardVM.getTerminalFontFamily = { [weak self] in self?.terminalFontFamily }
        boardVM.onAddPromptButton = { [weak self] button in
            self?.promptButtons.append(button)
            self?.scheduleSave()
        }
        boardVM.onUpdatePromptButton = { [weak self] updated in
            guard let self else { return }
            if let index = self.promptButtons.firstIndex(where: { $0.id == updated.id }) {
                self.promptButtons[index] = updated
                self.scheduleSave()
            }
        }
        boardVM.onDeletePromptButton = { [weak self] id in
            self?.promptButtons.removeAll { $0.id == id }
            self?.scheduleSave()
        }
        boardVM.onStateChanged = { [weak self] in
            self?.scheduleSave()
        }
        boardVM.getSkipCloseConfirmation = { [weak self] in self?.skipCloseConfirmation ?? false }
        boardVM.onSkipCloseConfirmationChanged = { [weak self] skip in
            self?.skipCloseConfirmation = skip
            self?.scheduleSave()
        }
        return boardVM
    }

    // MARK: - Terminal Commands

    func addTerminalOrEnvironment() {
        guard let envID = selectedEnvironmentID,
              let boardVM = boardViewModels[envID] else { return }
        if boardVM.canAddSession {
            let session = boardVM.addSession()
            if let session {
                boardVM.focusedSessionID = session.id
            }
        } else {
            // Max terminals reached — create new environment
            let currentEnv = environments.first { $0.id == envID }
            let baseName = currentEnv?.name ?? "Environment"
            let account = currentEnv.map { account(for: $0) } ?? defaultAccount
            let newEnv = addEnvironment(name: baseName + ".2", account: account, folderID: nil)
            let newBoardVM = boardViewModel(for: newEnv)
            let session = newBoardVM.addSession()
            if let session {
                newBoardVM.focusedSessionID = session.id
            }
        }
    }

    func focusEnvironmentUp() {
        let sorted = visibleEnvironmentsInOrder
        guard !sorted.isEmpty else { return }
        let currentIndex = sorted.firstIndex(where: { $0.id == selectedEnvironmentID }) ?? 0
        let targetIndex = currentIndex == 0 ? sorted.count - 1 : currentIndex - 1
        selectedEnvironmentID = sorted[targetIndex].id
        focusFocusedTerminalInSelectedEnvironment()
    }

    func focusEnvironmentDown() {
        let sorted = visibleEnvironmentsInOrder
        guard !sorted.isEmpty else { return }
        let currentIndex = sorted.firstIndex(where: { $0.id == selectedEnvironmentID }) ?? 0
        let targetIndex = currentIndex == sorted.count - 1 ? 0 : currentIndex + 1
        selectedEnvironmentID = sorted[targetIndex].id
        focusFocusedTerminalInSelectedEnvironment()
    }

    private func focusFocusedTerminalInSelectedEnvironment() {
        guard let envID = selectedEnvironmentID,
              let boardVM = boardViewModels[envID] else { return }
        let sessionID = boardVM.focusedSessionID ?? boardVM.sessions.first?.id
        guard let sessionID,
              let session = boardVM.sessions.first(where: { $0.id == sessionID }) else { return }
        boardVM.focusedSessionID = session.id
        boardVM.viewModel(for: session).makeFocused()
    }

    func focusTerminalLeft() {
        guard let envID = selectedEnvironmentID,
              let boardVM = boardViewModels[envID] else { return }
        let sorted = boardVM.sessions.sorted { $0.gridIndex < $1.gridIndex }
        guard !sorted.isEmpty else { return }
        let currentIndex = sorted.firstIndex(where: { $0.id == boardVM.focusedSessionID }) ?? 0
        let targetIndex = currentIndex == 0 ? sorted.count - 1 : currentIndex - 1
        let target = sorted[targetIndex]
        boardVM.focusedSessionID = target.id
        boardVM.viewModel(for: target).makeFocused()
    }

    func focusTerminalRight() {
        guard let envID = selectedEnvironmentID,
              let boardVM = boardViewModels[envID] else { return }
        let sorted = boardVM.sessions.sorted { $0.gridIndex < $1.gridIndex }
        guard !sorted.isEmpty else { return }
        let currentIndex = sorted.firstIndex(where: { $0.id == boardVM.focusedSessionID }) ?? 0
        let targetIndex = currentIndex == sorted.count - 1 ? 0 : currentIndex + 1
        let target = sorted[targetIndex]
        boardVM.focusedSessionID = target.id
        boardVM.viewModel(for: target).makeFocused()
    }

    func focusTerminal(at gridIndex: Int) {
        guard let envID = selectedEnvironmentID,
              let boardVM = boardViewModels[envID] else { return }
        let sorted = boardVM.sessions.sorted { $0.gridIndex < $1.gridIndex }
        guard gridIndex < sorted.count else { return }
        let session = sorted[gridIndex]
        boardVM.focusedSessionID = session.id
        boardVM.viewModel(for: session).makeFocused()
    }

    // MARK: - Close Focused Terminal

    var focusedTerminalTitle: String? {
        guard let envID = selectedEnvironmentID,
              let boardVM = boardViewModels[envID],
              let sessionID = boardVM.focusedSessionID,
              let session = boardVM.sessions.first(where: { $0.id == sessionID }) else { return nil }
        return session.title
    }

    func closeFocusedTerminal() {
        guard let envID = selectedEnvironmentID,
              let boardVM = boardViewModels[envID],
              let sessionID = boardVM.focusedSessionID,
              let session = boardVM.sessions.first(where: { $0.id == sessionID }) else { return }
        boardVM.removeSession(session)
    }

    // MARK: - Navigation

    func navigateToSession(environmentID: UUID, sessionID: UUID) {
        selectedEnvironmentID = environmentID
        if let boardVM = boardViewModels[environmentID] {
            boardVM.focusedSessionID = sessionID
            if let session = boardVM.sessions.first(where: { $0.id == sessionID }) {
                boardVM.viewModel(for: session).makeFocused()
            }
        }
    }

    // MARK: - Persistence

    func scheduleSave() {
        saveWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.saveNow()
        }
        saveWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + Constants.saveDebounceSeconds, execute: item)
    }

    private func saveNow() {
        saveWorkItem?.cancel()
        saveWorkItem = nil
        PersistenceService.save(snapshot: makeSnapshot())
    }

    // Captures the full app configuration (environments, terminals and their
    // layout, folders, prompt buttons, notification settings, font size) into a
    // single serializable value. Used for both autosave and backup export.
    func makeSnapshot() -> StoreSnapshot {
        StoreSnapshot(
            environments: sortedEnvironments.map { env in
                let boardVM = boardViewModels[env.id]
                // A board whose environment hasn't been viewed yet still holds
                // its terminals in pendingRestores rather than live sessions, so
                // fall back to those to avoid dropping them from the snapshot.
                let sessionSnapshots: [SessionSnapshot]
                if let boardVM, !boardVM.sessions.isEmpty {
                    sessionSnapshots = boardVM.sessions.map { session in
                        SessionSnapshot(
                            gridIndex: session.gridIndex,
                            title: session.title,
                            userEditedTitle: session.isUserEditedTitle,
                            sessionDescription: session.sessionDescription,
                            currentDirectory: session.currentDirectory
                        )
                    }
                } else {
                    sessionSnapshots = boardVM?.pendingRestores ?? []
                }
                return EnvironmentSnapshot(
                    id: env.id,
                    name: env.name,
                    sortOrder: env.sortOrder,
                    sessions: sessionSnapshots,
                    columnProportions: (boardVM?.columnProportions ?? []).map { Double($0) },
                    rowProportion: Double(boardVM?.rowProportion ?? 0.5),
                    folderID: env.folderID,
                    isStarred: env.isStarred,
                    accountID: env.accountID
                )
            },
            selectedEnvironmentID: selectedEnvironmentID,
            fontSize: Double(fontSize),
            notificationSettings: notificationSettings,
            promptButtons: promptButtons,
            skipCloseConfirmation: skipCloseConfirmation,
            folders: sortedFolders.map { folder in
                FolderSnapshot(
                    id: folder.id,
                    name: folder.name,
                    sortOrder: folder.sortOrder,
                    isExpanded: folder.isExpanded,
                    accountID: folder.accountID
                )
            },
            starColor: starColor,
            accounts: sortedAccounts.map { account in
                AccountSnapshot(
                    id: account.id,
                    name: account.name,
                    configDirectory: account.configDirectory,
                    showsGroup: account.showsGroup,
                    sortOrder: account.sortOrder,
                    isExpanded: account.isExpanded
                )
            },
            themeID: themeID,
            barStyle: barStyle.rawValue,
            glassOpacity: glassOpacity,
            terminalBackground: terminalBackgroundMode.rawValue,
            terminalCustomBackground: terminalCustomBackground,
            terminalTextColor: terminalTextColor,
            terminalFontFamily: terminalFontFamily,
            recentTerminalColors: recentTerminalColors
        )
    }

    private func loadFromDisk() {
        guard let snapshot = PersistenceService.load() else { return }
        apply(snapshot: snapshot)
    }

    // Replaces the entire in-memory configuration with a snapshot, tearing down
    // any live terminal sessions first. Shared by initial load and backup import.
    private func apply(snapshot: StoreSnapshot) {
        cleanupAllSessions()
        boardViewModels.removeAll()
        sidebarContainerSelection = nil

        accounts = (snapshot.accounts ?? []).map { accountSnapshot in
            Account(
                id: accountSnapshot.id,
                name: accountSnapshot.name,
                configDirectory: accountSnapshot.configDirectory,
                showsGroup: accountSnapshot.showsGroup,
                sortOrder: accountSnapshot.sortOrder,
                isExpanded: accountSnapshot.isExpanded
            )
        }
        if !accounts.contains(where: \.isDefault) {
            accounts.insert(Account(name: Strings.Accounts.defaultName, sortOrder: -1), at: 0)
        }
        environments = snapshot.environments.map { envSnapshot in
            Environment(
                id: envSnapshot.id,
                name: envSnapshot.name,
                sortOrder: envSnapshot.sortOrder,
                folderID: envSnapshot.folderID,
                isStarred: envSnapshot.isStarred ?? false,
                accountID: envSnapshot.accountID
            )
        }
        folders = (snapshot.folders ?? []).map { folderSnapshot in
            Folder(
                id: folderSnapshot.id,
                name: folderSnapshot.name,
                sortOrder: folderSnapshot.sortOrder,
                isExpanded: folderSnapshot.isExpanded,
                accountID: folderSnapshot.accountID
            )
        }
        // Drop dangling folder references so an environment whose folder no
        // longer exists reappears at the top level instead of vanishing.
        let folderIDs = Set(folders.map(\.id))
        for env in environments where env.folderID != nil && !folderIDs.contains(env.folderID!) {
            env.folderID = nil
        }
        selectedEnvironmentID = snapshot.selectedEnvironmentID
        fontSize = CGFloat(snapshot.fontSize)
        if let settings = snapshot.notificationSettings {
            notificationSettings = settings
        }
        if let buttons = snapshot.promptButtons {
            promptButtons = buttons
        }
        if let skip = snapshot.skipCloseConfirmation {
            skipCloseConfirmation = skip
        }
        starColor = snapshot.starColor ?? AppColors.defaultStarColor
        themeID = snapshot.themeID
        barStyle = snapshot.barStyle.flatMap(BarStyle.init(rawValue:)) ?? .liquidGlass
        glassOpacity = BarStyle.glassOpacity(stored: snapshot.glassOpacity)
        terminalBackgroundMode = snapshot.terminalBackground.flatMap(TerminalBackgroundMode.init(rawValue:)) ?? .dark
        terminalCustomBackground = snapshot.terminalCustomBackground.flatMap(AppColors.normalizedHex)
        terminalTextColor = snapshot.terminalTextColor.flatMap(AppColors.normalizedHex)
        terminalFontFamily = snapshot.terminalFontFamily
        recentTerminalColors = Array(
            (snapshot.recentTerminalColors ?? []).compactMap(AppColors.normalizedHex).prefix(TerminalPalette.recentColorsLimit)
        )

        // Pre-create board VMs with pending restores
        for envSnapshot in snapshot.environments {
            let boardVM = makeBoardViewModel(environmentID: envSnapshot.id)
            boardVM.columnProportions = envSnapshot.columnProportions.map { CGFloat($0) }
            boardVM.rowProportion = CGFloat(envSnapshot.rowProportion)
            boardVM.pendingRestores = envSnapshot.sessions
            boardViewModels[envSnapshot.id] = boardVM
        }
    }

    // MARK: - Backup Export / Import

    func exportBackup(to url: URL) throws {
        try PersistenceService.exportSnapshot(makeSnapshot(), to: url)
    }

    func importBackup(from url: URL) throws {
        let snapshot = try PersistenceService.importSnapshot(from: url)
        apply(snapshot: snapshot)
        saveNow()
    }

    private func cleanupAllSessions() {
        for (_, boardVM) in boardViewModels {
            boardVM.cleanupAllSessions()
        }
    }
}

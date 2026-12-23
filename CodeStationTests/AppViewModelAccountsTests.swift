import XCTest
@testable import CodeStation

// AppViewModel loads and saves the real store, so the on-disk store is
// preserved around each test and every test starts from an emptied view model.
final class AppViewModelAccountsTests: XCTestCase {

    private var savedStoreData: Data?
    private var workDirectory: URL!

    override func setUp() {
        super.setUp()
        savedStoreData = try? Data(contentsOf: PersistenceService.saveURL)
        workDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("codestation-accounts-tests-\(UUID().uuidString)")
    }

    override func tearDown() {
        if let savedStoreData {
            try? savedStoreData.write(to: PersistenceService.saveURL)
        } else {
            try? FileManager.default.removeItem(at: PersistenceService.saveURL)
        }
        try? FileManager.default.removeItem(at: workDirectory)
        super.tearDown()
    }

    private func makeSUT() -> AppViewModel {
        let vm = AppViewModel()
        for env in vm.environments { vm.removeEnvironment(env) }
        for folder in vm.folders { vm.removeFolder(folder) }
        for account in vm.accounts where !account.isDefault { vm.removeAccount(account) }
        vm.setShowsGroup(vm.defaultAccount, false)
        vm.blockedMoveMessage = nil
        return vm
    }

    private func configDirectory(_ name: String) -> String {
        workDirectory.appendingPathComponent(name).path
    }

    @discardableResult
    private func addPersonal(to vm: AppViewModel, showsGroup: Bool = true) -> Account {
        vm.addAccount(name: "Personal", configDirectory: configDirectory("personal"), showsGroup: showsGroup)!
    }

    private func startClaude(in env: Environment, of vm: AppViewModel) -> TerminalSession {
        let session = vm.boardViewModel(for: env).addSession()!
        session.isClaudeRunning = true
        return session
    }

    // MARK: - Accounts

    func testStartsWithOnlyTheDefaultAccount() {
        let vm = makeSUT()
        XCTAssertEqual(vm.accounts.count, 1)
        XCTAssertTrue(vm.defaultAccount.isDefault)
        XCTAssertNil(vm.defaultAccount.configDirectory)
    }

    func testAddAccountStoresTheNormalizedFolderAndInstallsItsHooks() {
        let vm = makeSUT()
        let account = vm.addAccount(name: "Personal", configDirectory: configDirectory("personal") + "/")

        XCTAssertEqual(account?.configDirectory, configDirectory("personal"))
        XCTAssertEqual(account?.showsGroup, true)
        XCTAssertEqual(vm.accounts.count, 2)
        XCTAssertTrue(HookManager.hasHooksInstalled(in: configDirectory("personal")))
    }

    func testAddAccountRejectsAFolderAnotherAccountUses() {
        let vm = makeSUT()
        addPersonal(to: vm)
        XCTAssertNil(vm.addAccount(name: "Copy", configDirectory: configDirectory("personal")))
        XCTAssertEqual(vm.accounts.count, 2)
    }

    func testAddAccountRejectsTheDefaultLoginFolderAndEmptyInput() {
        let vm = makeSUT()
        XCTAssertFalse(vm.isAvailableConfigDirectory("~/.claude"))
        XCTAssertFalse(vm.isAvailableConfigDirectory("  "))
        XCTAssertNil(vm.addAccount(name: "Default again", configDirectory: "~/.claude"))
        XCTAssertEqual(vm.accounts.count, 1)
    }

    func testRenameAccount() {
        let vm = makeSUT()
        let account = addPersonal(to: vm)
        vm.renameAccount(account, to: "Side projects")
        XCTAssertEqual(account.name, "Side projects")
    }

    func testDefaultAccountCannotBeRemoved() {
        let vm = makeSUT()
        XCTAssertFalse(vm.canRemoveAccount(vm.defaultAccount))
        XCTAssertFalse(vm.removeAccount(vm.defaultAccount))
        XCTAssertEqual(vm.accounts.count, 1)
    }

    func testRemoveAccountHandsItsFoldersAndEnvironmentsToTheDefaultLogin() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        vm.sidebarContainerSelection = .account(personal.id)
        let folder = vm.addFolder(name: "Bots")
        let topLevel = vm.addEnvironment(name: "Casita")
        vm.sidebarContainerSelection = .folder(folder.id)
        let inFolder = vm.addEnvironment(name: "Telegram")
        vm.sidebarContainerSelection = .account(personal.id)

        XCTAssertTrue(vm.removeAccount(personal))

        XCTAssertEqual(vm.accounts.count, 1)
        XCTAssertTrue(vm.account(for: folder).isDefault)
        XCTAssertTrue(vm.account(for: topLevel).isDefault)
        XCTAssertTrue(vm.account(for: inFolder).isDefault)
        XCTAssertEqual(inFolder.folderID, folder.id)
        XCTAssertNil(vm.sidebarContainerSelection)
    }

    func testAccountWithARunningClaudeSessionCannotBeRemoved() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        vm.sidebarContainerSelection = .account(personal.id)
        let env = vm.addEnvironment(name: "Casita")
        _ = startClaude(in: env, of: vm)

        XCTAssertFalse(vm.canRemoveAccount(personal))
        XCTAssertFalse(vm.removeAccount(personal))
        XCTAssertEqual(vm.account(for: env).id, personal.id)
    }

    // MARK: - Account of an environment

    func testEnvironmentWithoutAccountUsesTheDefaultLogin() {
        let vm = makeSUT()
        let env = vm.addEnvironment(name: "Work")
        env.accountID = nil
        XCTAssertTrue(vm.account(for: env).isDefault)
        XCTAssertNil(vm.accountConfigDirectory(forEnvironmentID: env.id))
    }

    func testEnvironmentWithAnUnknownAccountUsesTheDefaultLogin() {
        let vm = makeSUT()
        let env = vm.addEnvironment(name: "Work")
        env.accountID = UUID()
        XCTAssertTrue(vm.account(for: env).isDefault)
    }

    func testEnvironmentInAFolderUsesTheFoldersAccount() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        let folder = vm.addFolder(name: "Bots")
        let env = vm.addEnvironment(name: "Telegram")
        vm.moveEnvironment(env, toFolder: folder.id)
        vm.moveFolder(folder, toAccount: personal)
        env.accountID = nil

        XCTAssertEqual(vm.account(for: env).id, personal.id)
        XCTAssertEqual(vm.accountConfigDirectory(forEnvironmentID: env.id), configDirectory("personal"))
    }

    func testBoardReadsTheConfigDirectoryOfItsEnvironmentsAccount() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        vm.sidebarContainerSelection = .account(personal.id)
        let env = vm.addEnvironment(name: "Casita")
        XCTAssertEqual(vm.boardViewModel(for: env).getAccountConfigDirectory?(), configDirectory("personal"))
    }

    // MARK: - Sidebar sections

    func testSingleAccountListsEverythingUngroupedUntilItsGroupIsShown() {
        let vm = makeSUT()
        let folder = vm.addFolder(name: "Work")
        let env = vm.addEnvironment(name: "iOS")

        XCTAssertEqual(vm.sidebarSections, [.ungrouped])
        XCTAssertEqual(vm.folders(in: .ungrouped).map(\.id), [folder.id])
        XCTAssertEqual(vm.topLevelEnvironments(in: .ungrouped).map(\.id), [env.id])

        vm.setShowsGroup(vm.defaultAccount, true)

        let group = SidebarSection.group(vm.defaultAccount.id)
        XCTAssertEqual(vm.sidebarSections, [.ungrouped, group])
        XCTAssertTrue(vm.folders(in: .ungrouped).isEmpty)
        XCTAssertTrue(vm.topLevelEnvironments(in: .ungrouped).isEmpty)
        XCTAssertEqual(vm.folders(in: group).map(\.id), [folder.id])
        XCTAssertEqual(vm.topLevelEnvironments(in: group).map(\.id), [env.id])
        XCTAssertTrue(vm.account(for: env).isDefault)
    }

    func testShownGroupListsOnlyItsOwnAccount() {
        let vm = makeSUT()
        let work = vm.addEnvironment(name: "iOS")
        let personal = addPersonal(to: vm)
        vm.sidebarContainerSelection = .account(personal.id)
        let casita = vm.addEnvironment(name: "Casita")

        XCTAssertEqual(vm.topLevelEnvironments(in: .ungrouped).map(\.id), [work.id])
        XCTAssertEqual(vm.topLevelEnvironments(in: .group(personal.id)).map(\.id), [casita.id])
    }

    func testAccountWithAHiddenGroupIsListedUngrouped() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        vm.sidebarContainerSelection = .account(personal.id)
        let casita = vm.addEnvironment(name: "Casita")

        vm.setShowsGroup(personal, false)

        XCTAssertEqual(vm.sidebarSections, [.ungrouped])
        XCTAssertEqual(vm.topLevelEnvironments(in: .ungrouped).map(\.id), [casita.id])
        XCTAssertEqual(vm.account(for: casita).id, personal.id)
        XCTAssertNil(vm.sidebarContainerSelection)
    }

    func testCollapsedGroupHidesItsEnvironments() {
        let vm = makeSUT()
        let work = vm.addEnvironment(name: "iOS")
        let personal = addPersonal(to: vm)
        vm.sidebarContainerSelection = .account(personal.id)
        let casita = vm.addEnvironment(name: "Casita")
        XCTAssertEqual(vm.visibleEnvironmentsInOrder.map(\.id), [work.id, casita.id])

        vm.setAccountExpanded(personal, expanded: false)

        XCTAssertFalse(vm.isVisibleInSidebar(casita))
        XCTAssertEqual(vm.visibleEnvironmentsInOrder.map(\.id), [work.id])
        XCTAssertNil(vm.sidebarSelectedEnvironmentID)
        XCTAssertEqual(vm.selectedEnvironmentID, casita.id)
    }

    func testReorderingInsideAGroupLeavesOtherSectionsAlone() {
        let vm = makeSUT()
        let work = vm.addEnvironment(name: "iOS")
        let personal = addPersonal(to: vm)
        vm.sidebarContainerSelection = .account(personal.id)
        let first = vm.addEnvironment(name: "Casita")
        vm.sidebarContainerSelection = .account(personal.id)
        let second = vm.addEnvironment(name: "Bots")
        vm.sidebarContainerSelection = .account(personal.id)
        let firstFolder = vm.addFolder(name: "A")
        let secondFolder = vm.addFolder(name: "B")
        let group = SidebarSection.group(personal.id)

        vm.moveEnvironment(from: IndexSet(integer: 1), to: 0, inFolder: nil, section: group)
        vm.moveFolder(from: IndexSet(integer: 1), to: 0, in: group)

        XCTAssertEqual(vm.topLevelEnvironments(in: group).map(\.id), [second.id, first.id])
        XCTAssertEqual(vm.folders(in: group).map(\.id), [secondFolder.id, firstFolder.id])
        XCTAssertEqual(vm.topLevelEnvironments(in: .ungrouped).map(\.id), [work.id])
    }

    // MARK: - Where new folders and environments go

    func testSelectedGroupReceivesNewFoldersAndEnvironments() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        vm.toggleContainerSelection(.account(personal.id))

        let folder = vm.addFolder(name: "Bots")
        let env = vm.addEnvironment(name: "Casita")

        XCTAssertEqual(vm.account(for: folder).id, personal.id)
        XCTAssertEqual(vm.account(for: env).id, personal.id)
        XCTAssertNil(env.folderID)
    }

    func testSelectedFolderReceivesNewEnvironments() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        vm.toggleContainerSelection(.account(personal.id))
        let folder = vm.addFolder(name: "Bots")
        vm.toggleContainerSelection(.folder(folder.id))

        let env = vm.addEnvironment(name: "Telegram")

        XCTAssertEqual(env.folderID, folder.id)
        XCTAssertEqual(vm.account(for: env).id, personal.id)
    }

    func testSelectedFolderKeepsNewFoldersInItsAccount() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        vm.toggleContainerSelection(.account(personal.id))
        let folder = vm.addFolder(name: "Bots")
        vm.toggleContainerSelection(.folder(folder.id))

        XCTAssertEqual(vm.account(for: vm.addFolder(name: "More bots")).id, personal.id)
    }

    func testWithoutAHeaderSelectedNewItemsStayInTheCurrentEnvironmentsAccount() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        vm.toggleContainerSelection(.account(personal.id))
        let casita = vm.addEnvironment(name: "Casita")
        XCTAssertEqual(vm.selectedEnvironmentID, casita.id)
        XCTAssertNil(vm.sidebarContainerSelection)

        let env = vm.addEnvironment(name: "Bots")
        let folder = vm.addFolder(name: "Later")

        XCTAssertEqual(vm.account(for: env).id, personal.id)
        XCTAssertNil(env.folderID)
        XCTAssertEqual(vm.account(for: folder).id, personal.id)
    }

    func testWithNothingSelectedNewItemsUseTheDefaultLogin() {
        let vm = makeSUT()
        addPersonal(to: vm)
        XCTAssertTrue(vm.account(for: vm.addEnvironment(name: "Work")).isDefault)
    }

    func testOverflowEnvironmentStaysInTheAccountOfTheFullOne() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        vm.toggleContainerSelection(.account(personal.id))
        let env = vm.addEnvironment(name: "Casita")
        let board = vm.boardViewModel(for: env)
        for _ in 0..<BoardViewModel.maxSessions { board.addSession() }
        let workFolder = vm.addFolder(name: "Elsewhere")
        vm.moveFolder(workFolder, toAccount: vm.defaultAccount)
        vm.sidebarContainerSelection = .folder(workFolder.id)

        vm.addTerminalOrEnvironment()

        let overflow = vm.environments.first { $0.name == "Casita.2" }
        XCTAssertNotNil(overflow)
        XCTAssertEqual(overflow.map { vm.account(for: $0).id }, personal.id)
        XCTAssertNil(overflow?.folderID)
    }

    // MARK: - Header selection

    func testTogglingAHeaderSelectsAndDeselectsIt() {
        let vm = makeSUT()
        let folder = vm.addFolder(name: "Work")
        vm.toggleContainerSelection(.folder(folder.id))
        XCTAssertEqual(vm.sidebarContainerSelection, .folder(folder.id))
        vm.toggleContainerSelection(.folder(folder.id))
        XCTAssertNil(vm.sidebarContainerSelection)
    }

    func testSelectedHeaderTakesTheHighlightButKeepsTheBoard() {
        let vm = makeSUT()
        let env = vm.addEnvironment(name: "iOS")
        let folder = vm.addFolder(name: "Work")

        vm.toggleContainerSelection(.folder(folder.id))

        XCTAssertNil(vm.sidebarSelectedEnvironmentID)
        XCTAssertEqual(vm.selectedEnvironmentID, env.id)
    }

    func testListClearingItsSelectionKeepsTheBoardWhileAHeaderIsSelected() {
        let vm = makeSUT()
        let env = vm.addEnvironment(name: "iOS")
        let folder = vm.addFolder(name: "Work")
        vm.toggleContainerSelection(.folder(folder.id))

        vm.sidebarSelectedEnvironmentID = nil

        XCTAssertEqual(vm.selectedEnvironmentID, env.id)
        XCTAssertEqual(vm.sidebarContainerSelection, .folder(folder.id))
    }

    func testClickingAnEnvironmentDeselectsTheHeader() {
        let vm = makeSUT()
        let env = vm.addEnvironment(name: "iOS")
        let folder = vm.addFolder(name: "Work")
        vm.toggleContainerSelection(.folder(folder.id))

        vm.sidebarSelectedEnvironmentID = env.id

        XCTAssertNil(vm.sidebarContainerSelection)
        XCTAssertEqual(vm.sidebarSelectedEnvironmentID, env.id)
    }

    func testSwitchingEnvironmentDeselectsTheHeader() {
        let vm = makeSUT()
        let first = vm.addEnvironment(name: "iOS")
        vm.addEnvironment(name: "Android")
        let folder = vm.addFolder(name: "Work")
        vm.toggleContainerSelection(.folder(folder.id))

        vm.selectedEnvironmentID = first.id

        XCTAssertNil(vm.sidebarContainerSelection)
    }

    func testRemovingTheSelectedFolderDeselectsIt() {
        let vm = makeSUT()
        let folder = vm.addFolder(name: "Work")
        vm.toggleContainerSelection(.folder(folder.id))
        vm.removeFolder(folder)
        XCTAssertNil(vm.sidebarContainerSelection)
    }

    // MARK: - Moving between accounts

    func testMoveEnvironmentToAccountPlacesItAtTheTopLevelOfThatAccount() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        let folder = vm.addFolder(name: "Work")
        let env = vm.addEnvironment(name: "Casita")
        vm.moveEnvironment(env, toFolder: folder.id)

        XCTAssertTrue(vm.moveEnvironment(env, toAccount: personal))

        XCTAssertNil(env.folderID)
        XCTAssertEqual(vm.account(for: env).id, personal.id)
        XCTAssertEqual(vm.topLevelEnvironments(in: .group(personal.id)).map(\.id), [env.id])
        XCTAssertNil(vm.blockedMoveMessage)
    }

    func testDroppingAnEnvironmentOnAGroupMovesItThere() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        let env = vm.addEnvironment(name: "Casita")

        XCTAssertTrue(vm.handleEnvironmentDrop([env.id.uuidString], toAccount: personal))
        XCTAssertEqual(vm.account(for: env).id, personal.id)
        XCTAssertFalse(vm.handleEnvironmentDrop(["not-a-uuid"], toAccount: personal))
    }

    func testMovingIntoAFolderOfAnotherAccountAdoptsThatAccount() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        vm.toggleContainerSelection(.account(personal.id))
        let folder = vm.addFolder(name: "Bots")
        vm.sidebarContainerSelection = nil
        let env = vm.addEnvironment(name: "Casita")
        XCTAssertTrue(vm.account(for: env).isDefault)

        XCTAssertTrue(vm.moveEnvironment(env, toFolder: folder.id))

        XCTAssertEqual(vm.account(for: env).id, personal.id)
    }

    func testMovingOutOfAFolderKeepsTheFoldersAccount() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        vm.toggleContainerSelection(.account(personal.id))
        let folder = vm.addFolder(name: "Bots")
        vm.toggleContainerSelection(.folder(folder.id))
        let env = vm.addEnvironment(name: "Telegram")

        XCTAssertTrue(vm.moveEnvironment(env, toFolder: nil))

        XCTAssertNil(env.folderID)
        XCTAssertEqual(vm.account(for: env).id, personal.id)
    }

    func testRemovingAFolderKeepsItsEnvironmentsInItsAccount() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        vm.toggleContainerSelection(.account(personal.id))
        let folder = vm.addFolder(name: "Bots")
        vm.toggleContainerSelection(.folder(folder.id))
        let env = vm.addEnvironment(name: "Telegram")
        env.accountID = nil

        vm.removeFolder(folder)

        XCTAssertEqual(vm.account(for: env).id, personal.id)
    }

    func testEnvironmentWithARunningClaudeSessionCannotChangeAccount() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        let env = vm.addEnvironment(name: "Work")
        let session = startClaude(in: env, of: vm)

        XCTAssertFalse(vm.moveEnvironment(env, toAccount: personal))

        XCTAssertTrue(vm.account(for: env).isDefault)
        XCTAssertEqual(vm.blockedMoveMessage, Strings.Accounts.environmentMoveBlocked("Work"))

        vm.blockedMoveMessage = nil
        session.isClaudeRunning = false
        XCTAssertTrue(vm.moveEnvironment(env, toAccount: personal))
        XCTAssertEqual(vm.account(for: env).id, personal.id)
        XCTAssertNil(vm.blockedMoveMessage)
    }

    func testRunningClaudeSessionBlocksDropsThatChangeAccount() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        vm.toggleContainerSelection(.account(personal.id))
        let folder = vm.addFolder(name: "Bots")
        let target = vm.addEnvironment(name: "Casita")
        vm.sidebarContainerSelection = nil
        vm.selectedEnvironmentID = nil
        let env = vm.addEnvironment(name: "Work")
        _ = startClaude(in: env, of: vm)

        XCTAssertFalse(vm.handleEnvironmentDrop([env.id.uuidString], toFolder: folder.id))
        XCTAssertFalse(vm.handleEnvironmentDrop([env.id.uuidString], before: target))
        XCTAssertFalse(vm.handleEnvironmentDrop([env.id.uuidString], toAccount: personal))

        XCTAssertNil(env.folderID)
        XCTAssertTrue(vm.account(for: env).isDefault)
    }

    func testRunningClaudeSessionStillAllowsMovesInsideItsAccount() {
        let vm = makeSUT()
        let folder = vm.addFolder(name: "Work")
        let env = vm.addEnvironment(name: "iOS")
        _ = startClaude(in: env, of: vm)

        XCTAssertTrue(vm.moveEnvironment(env, toFolder: folder.id))

        XCTAssertEqual(env.folderID, folder.id)
        XCTAssertNil(vm.blockedMoveMessage)
    }

    func testDroppingBeforeARowOfAnotherGroupAdoptsItsAccount() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        vm.toggleContainerSelection(.account(personal.id))
        let target = vm.addEnvironment(name: "Casita")
        vm.sidebarContainerSelection = nil
        vm.selectedEnvironmentID = nil
        let env = vm.addEnvironment(name: "Work")

        XCTAssertTrue(vm.moveEnvironment(env, before: target))

        XCTAssertEqual(vm.account(for: env).id, personal.id)
        XCTAssertEqual(vm.topLevelEnvironments(in: .group(personal.id)).map(\.id), [env.id, target.id])
    }

    func testReorderingUngroupedRowsOfDifferentAccountsKeepsEachAccount() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm, showsGroup: false)
        let work = vm.addEnvironment(name: "Work")
        let casita = vm.addEnvironment(name: "Casita")
        vm.moveEnvironment(casita, toAccount: personal)
        _ = startClaude(in: casita, of: vm)

        XCTAssertTrue(vm.moveEnvironment(casita, before: work))

        XCTAssertEqual(vm.account(for: casita).id, personal.id)
        XCTAssertTrue(vm.account(for: work).isDefault)
        XCTAssertEqual(vm.topLevelEnvironments(in: .ungrouped).map(\.id), [casita.id, work.id])
    }

    func testMoveFolderToAccountTakesItsEnvironmentsAlong() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        let folder = vm.addFolder(name: "Bots")
        vm.toggleContainerSelection(.folder(folder.id))
        let env = vm.addEnvironment(name: "Telegram")

        XCTAssertTrue(vm.moveFolder(folder, toAccount: personal))

        XCTAssertEqual(vm.account(for: folder).id, personal.id)
        XCTAssertEqual(vm.account(for: env).id, personal.id)
        XCTAssertEqual(env.folderID, folder.id)
        XCTAssertEqual(vm.folders(in: .group(personal.id)).map(\.id), [folder.id])
    }

    func testFolderWithARunningClaudeSessionCannotChangeAccount() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        let folder = vm.addFolder(name: "Bots")
        vm.toggleContainerSelection(.folder(folder.id))
        let env = vm.addEnvironment(name: "Telegram")
        _ = startClaude(in: env, of: vm)

        XCTAssertFalse(vm.moveFolder(folder, toAccount: personal))

        XCTAssertTrue(vm.account(for: folder).isDefault)
        XCTAssertEqual(vm.blockedMoveMessage, Strings.Accounts.folderMoveBlocked("Bots"))
    }

    func testOtherAccountsExcludesTheCurrentOne() {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        XCTAssertEqual(vm.otherAccounts(than: vm.defaultAccount).map(\.id), [personal.id])
        XCTAssertEqual(vm.otherAccounts(than: personal).map(\.id), [vm.defaultAccount.id])
    }

    // MARK: - Started terminals follow the move

    private func startedTerminal(in env: Environment, of vm: AppViewModel) -> TerminalSessionViewModel {
        let board = vm.boardViewModel(for: env)
        let sessionVM = board.viewModel(for: board.addSession()!)
        sessionVM.accountFileDirectory = workDirectory.appendingPathComponent("account-files")
        sessionVM.pty = TerminalPTY()
        sessionVM.writeAccountFile()
        return sessionVM
    }

    private func accountFileContents(_ sessionVM: TerminalSessionViewModel) throws -> String {
        try String(contentsOf: sessionVM.accountFileURL, encoding: .utf8)
    }

    func testMovingAnEnvironmentRewritesItsTerminalsAccountFiles() throws {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        let env = vm.addEnvironment(name: "Casita")
        let terminal = startedTerminal(in: env, of: vm)
        XCTAssertEqual(try accountFileContents(terminal), "")

        vm.moveEnvironment(env, toAccount: personal)
        XCTAssertEqual(try accountFileContents(terminal), configDirectory("personal"))

        vm.moveEnvironment(env, toAccount: vm.defaultAccount)
        XCTAssertEqual(try accountFileContents(terminal), "")
    }

    func testMovingAFolderRewritesItsTerminalsAccountFiles() throws {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        let folder = vm.addFolder(name: "Bots")
        vm.toggleContainerSelection(.folder(folder.id))
        let env = vm.addEnvironment(name: "Telegram")
        let terminal = startedTerminal(in: env, of: vm)

        vm.moveFolder(folder, toAccount: personal)

        XCTAssertEqual(try accountFileContents(terminal), configDirectory("personal"))
    }

    func testRemovingAnAccountRewritesItsTerminalsAccountFiles() throws {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        vm.toggleContainerSelection(.account(personal.id))
        let env = vm.addEnvironment(name: "Casita")
        let terminal = startedTerminal(in: env, of: vm)
        XCTAssertEqual(try accountFileContents(terminal), configDirectory("personal"))

        vm.removeAccount(personal)

        XCTAssertEqual(try accountFileContents(terminal), "")
    }

    // MARK: - Hooks

    func testInstallHooksCoversEveryAccount() throws {
        let vm = makeSUT()
        addPersonal(to: vm)
        try FileManager.default.removeItem(atPath: HookManager.settingsFilePath(in: configDirectory("personal")))

        try vm.installHooks()

        XCTAssertTrue(HookManager.hasHooksInstalled(in: configDirectory("personal")))
        XCTAssertTrue(HookManager.isInstalled)
    }

    // MARK: - Persistence

    func testSnapshotCarriesAccountsAndMembership() throws {
        let vm = makeSUT()
        let personal = addPersonal(to: vm)
        vm.setAccountExpanded(personal, expanded: false)
        vm.toggleContainerSelection(.account(personal.id))
        let folder = vm.addFolder(name: "Bots")
        let env = vm.addEnvironment(name: "Casita")

        let snapshot = vm.makeSnapshot()

        let saved = try XCTUnwrap(snapshot.accounts?.first { $0.id == personal.id })
        XCTAssertEqual(snapshot.accounts?.count, 2)
        XCTAssertEqual(saved.name, "Personal")
        XCTAssertEqual(saved.configDirectory, configDirectory("personal"))
        XCTAssertTrue(saved.showsGroup)
        XCTAssertFalse(saved.isExpanded)
        XCTAssertEqual(snapshot.folders?.first { $0.id == folder.id }?.accountID, personal.id)
        XCTAssertEqual(snapshot.environments.first { $0.id == env.id }?.accountID, personal.id)
    }

    func testImportRestoresAccountsAndMembership() throws {
        let source = makeSUT()
        let personal = addPersonal(to: source)
        source.toggleContainerSelection(.account(personal.id))
        let folder = source.addFolder(name: "Bots")
        let env = source.addEnvironment(name: "Casita")
        let url = workDirectory.appendingPathComponent("backup.json")
        try FileManager.default.createDirectory(at: workDirectory, withIntermediateDirectories: true)
        try source.exportBackup(to: url)

        let vm = makeSUT()
        try vm.importBackup(from: url)

        let restored = try XCTUnwrap(vm.accounts.first { $0.id == personal.id })
        XCTAssertEqual(vm.accounts.count, 2)
        XCTAssertEqual(restored.configDirectory, configDirectory("personal"))
        XCTAssertTrue(restored.showsGroup)
        XCTAssertEqual(vm.folder(withID: folder.id).map { vm.account(for: $0).id }, personal.id)
        XCTAssertEqual(vm.environment(withID: env.id).map { vm.account(for: $0).id }, personal.id)
    }

    func testImportOfAStoreSavedBeforeAccountsKeepsTheDefaultLogin() throws {
        let envID = UUID()
        let legacy = StoreSnapshot(
            environments: [
                EnvironmentSnapshot(id: envID, name: "Old", sortOrder: 0, sessions: [], columnProportions: [], rowProportion: 0.5)
            ],
            selectedEnvironmentID: envID,
            fontSize: 13
        )
        let url = workDirectory.appendingPathComponent("legacy.json")
        try FileManager.default.createDirectory(at: workDirectory, withIntermediateDirectories: true)
        try PersistenceService.exportSnapshot(legacy, to: url)

        let vm = makeSUT()
        addPersonal(to: vm)
        try vm.importBackup(from: url)

        XCTAssertEqual(vm.accounts.count, 1)
        XCTAssertTrue(vm.defaultAccount.isDefault)
        XCTAssertEqual(vm.environment(withID: envID).map { vm.account(for: $0).isDefault }, true)
        XCTAssertEqual(vm.sidebarSections, [.ungrouped])
    }
}

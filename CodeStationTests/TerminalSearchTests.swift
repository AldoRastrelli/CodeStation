import XCTest
import SwiftUI
import WebKit
@testable import CodeStation

final class TerminalSearchMatchesTests: XCTestCase {

    func testCurrentMatchIsCountedFromOne() {
        let matches = TerminalSearchMatches(index: 0, count: 4)
        XCTAssertEqual(matches.current, 1)
        XCTAssertEqual(matches.summary, "1 of 4")
    }

    func testLastMatch() {
        XCTAssertEqual(TerminalSearchMatches(index: 3, count: 4).summary, "4 of 4")
    }

    func testNoMatches() {
        let matches = TerminalSearchMatches(index: -1, count: 0)
        XCTAssertNil(matches.current)
        XCTAssertEqual(matches.summary, "No results")
    }

    func testMatchesWithoutACurrentOneShowTheCount() {
        XCTAssertEqual(TerminalSearchMatches(index: -1, count: 1200).summary, "1200 results")
        XCTAssertEqual(TerminalSearchMatches(index: -1, count: 1).summary, "1 result")
    }

    func testIndexPastTheCountIsNotACurrentMatch() {
        XCTAssertNil(TerminalSearchMatches(index: 4, count: 4).current)
    }

    func testNegativeCountIsNoMatches() {
        XCTAssertEqual(TerminalSearchMatches(index: 0, count: -2).summary, "No results")
    }
}

final class TerminalSearchViewModelTests: XCTestCase {

    private func makeSUT() -> TerminalSessionViewModel {
        TerminalSessionViewModel(session: TerminalSession(gridIndex: 0))
    }

    // MARK: - Script

    func testNoScriptWithoutAQuery() {
        XCTAssertNil(makeSUT().searchScript(forward: true, incremental: true))
    }

    func testScriptCarriesTheQueryAndTheDirection() {
        let vm = makeSUT()
        vm.searchQuery = "beta"
        XCTAssertEqual(vm.searchScript(forward: true, incremental: true), "window.searchFind(\"beta\", true, true)")
        XCTAssertEqual(vm.searchScript(forward: false, incremental: false), "window.searchFind(\"beta\", false, false)")
    }

    func testScriptEscapesQuotesAndBackslashes() {
        let vm = makeSUT()
        vm.searchQuery = "say \"hi\" \\ bye"
        XCTAssertEqual(
            vm.searchScript(forward: true, incremental: false),
            "window.searchFind(\"say \\\"hi\\\" \\\\ bye\", true, false)"
        )
    }

    // MARK: - Opening and closing

    func testStartSearchShowsTheBarAndAsksForFocus() {
        let vm = makeSUT()
        vm.startSearch()
        XCTAssertTrue(vm.isSearching)
        XCTAssertEqual(vm.searchFocusRequest, 1)
    }

    func testStartSearchAgainAsksForFocusAgain() {
        let vm = makeSUT()
        vm.startSearch()
        vm.startSearch()
        XCTAssertEqual(vm.searchFocusRequest, 2)
    }

    func testEndSearchHidesTheBarAndKeepsTheQuery() {
        let vm = makeSUT()
        vm.startSearch()
        vm.updateSearchQuery("beta")
        vm.recordSearchResults(index: 0, count: 2)

        vm.endSearch()

        XCTAssertFalse(vm.isSearching)
        XCTAssertNil(vm.searchMatches)
        XCTAssertEqual(vm.searchQuery, "beta")
    }

    func testStartSearchWhileOpenOnlyAsksForFocus() {
        let vm = makeSUT()
        vm.startSearch()
        vm.updateSearchQuery("beta")
        vm.recordSearchResults(index: 2, count: 4)

        vm.startSearch()

        XCTAssertTrue(vm.isSearching)
        XCTAssertEqual(vm.searchMatches, TerminalSearchMatches(index: 2, count: 4))
    }

    func testFindNextAndPreviousShowTheBar() {
        let next = makeSUT()
        next.findNext()
        XCTAssertTrue(next.isSearching)

        let previous = makeSUT()
        previous.findPrevious()
        XCTAssertTrue(previous.isSearching)
    }

    // MARK: - Results

    func testResultsAreKeptWhileSearching() {
        let vm = makeSUT()
        vm.startSearch()
        vm.updateSearchQuery("beta")

        vm.recordSearchResults(index: 1, count: 4)

        XCTAssertEqual(vm.searchMatches, TerminalSearchMatches(index: 1, count: 4))
        XCTAssertEqual(vm.searchSummary, "2 of 4")
    }

    func testResultsThatArriveAfterTheBarClosedAreDropped() {
        let vm = makeSUT()
        vm.searchQuery = "beta"
        vm.recordSearchResults(index: 0, count: 4)
        XCTAssertNil(vm.searchMatches)
    }

    func testClearingTheQueryClearsTheResults() {
        let vm = makeSUT()
        vm.startSearch()
        vm.updateSearchQuery("beta")
        vm.recordSearchResults(index: 0, count: 4)

        vm.updateSearchQuery("")

        XCTAssertNil(vm.searchMatches)
        XCTAssertEqual(vm.searchSummary, "")
    }

    func testSummaryIsEmptyBeforeTheFirstResult() {
        let vm = makeSUT()
        vm.startSearch()
        vm.updateSearchQuery("beta")
        XCTAssertEqual(vm.searchSummary, "")
    }
}

final class TerminalSearchShortcutTests: XCTestCase {

    private func keyDown(_ characters: String, _ flags: NSEvent.ModifierFlags) throws -> NSEvent {
        try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: flags,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: characters,
            charactersIgnoringModifiers: characters,
            isARepeat: false,
            keyCode: 0
        ))
    }

    func testFindShortcutsBelongToTheMenu() throws {
        XCTAssertTrue(TerminalWebView.belongsToMenu(try keyDown("f", .command)))
        XCTAssertTrue(TerminalWebView.belongsToMenu(try keyDown("g", .command)))
        XCTAssertTrue(TerminalWebView.belongsToMenu(try keyDown("G", [.command, .shift])))
    }

    func testOtherKeysStayWithTheTerminal() throws {
        XCTAssertFalse(TerminalWebView.belongsToMenu(try keyDown("f", [])))
        XCTAssertFalse(TerminalWebView.belongsToMenu(try keyDown("f", .control)))
        XCTAssertFalse(TerminalWebView.belongsToMenu(try keyDown("F", [.command, .shift])))
        XCTAssertFalse(TerminalWebView.belongsToMenu(try keyDown("c", .command)))
    }
}

final class TerminalSearchMenuTests: XCTestCase {

    private func menuItems(in menu: NSMenu?) -> [NSMenuItem] {
        (menu?.items ?? []).flatMap { [$0] + menuItems(in: $0.submenu) }
    }

    private func item(titled title: String) -> NSMenuItem? {
        menuItems(in: NSApp.mainMenu).first { $0.title == title }
    }

    func testFindCommandsAreInTheMenuWithTheirShortcuts() throws {
        let find = try XCTUnwrap(item(titled: "Find…"))
        XCTAssertEqual(find.keyEquivalent, "f")
        XCTAssertEqual(find.keyEquivalentModifierMask, .command)

        let next = try XCTUnwrap(item(titled: "Find Next"))
        XCTAssertEqual(next.keyEquivalent, "g")
        XCTAssertEqual(next.keyEquivalentModifierMask, .command)

        let previous = try XCTUnwrap(item(titled: "Find Previous"))
        XCTAssertEqual(previous.keyEquivalent.lowercased(), "g")
        XCTAssertTrue(previous.keyEquivalentModifierMask.contains(.command))
    }

    func testNoOtherMenuItemUsesTheFindShortcut() {
        let users = menuItems(in: NSApp.mainMenu).filter {
            $0.keyEquivalent == "f" && $0.keyEquivalentModifierMask == .command
        }
        XCTAssertEqual(users.map(\.title), ["Find…"])
    }
}

final class TerminalSearchPageTests: XCTestCase {

    func testSearchAddonShipsWithTheAppAndThePageLoadsIt() throws {
        let bundle = Bundle(for: AppViewModel.self)
        XCTAssertNotNil(bundle.url(forResource: "xterm-addon-search", withExtension: "js"))
        let url = try XCTUnwrap(bundle.url(forResource: "terminal", withExtension: "html"))
        let page = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(page.contains("<script src=\"xterm-addon-search.js\"></script>"))
        XCTAssertTrue(page.contains("allowProposedApi: true"))
        XCTAssertTrue(page.contains("messageHandlers.search.postMessage"))
    }
}

/// Runs the search against a real terminal page inside a window.
final class TerminalSearchHostedTests: XCTestCase {

    private var viewModel: TerminalSessionViewModel!
    private var window: NSWindow!

    override func setUp() {
        super.setUp()
        viewModel = TerminalSessionViewModel(session: TerminalSession(gridIndex: 0))
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 700, height: 400),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.contentView = NSHostingView(rootView: TerminalContainerView(viewModel: viewModel, onClose: {}))
        window.orderFront(nil)
        spin(2)
    }

    override func tearDown() {
        window.orderOut(nil)
        viewModel.cleanup()
        window = nil
        viewModel = nil
        super.tearDown()
    }

    private func spin(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    private func write(_ text: String) throws {
        let webView = try XCTUnwrap(viewModel.webView)
        let done = expectation(description: "write")
        webView.evaluateJavaScript("term.reset(); term.write('\(text)'); 1") { _, _ in done.fulfill() }
        wait(for: [done], timeout: 5)
        spin(0.5)
    }

    func testTypingAQueryReportsTheMatches() throws {
        try write("alpha beta gamma\\r\\nBeta again, and beta once more\\r\\nlast BETA line")
        viewModel.startSearch()

        viewModel.updateSearchQuery("beta")
        spin(1)
        XCTAssertEqual(viewModel.searchMatches, TerminalSearchMatches(index: 0, count: 4))

        viewModel.findNext()
        spin(1)
        XCTAssertEqual(viewModel.searchSummary, "2 of 4")

        viewModel.findPrevious()
        spin(1)
        XCTAssertEqual(viewModel.searchSummary, "1 of 4")
    }

    func testTheSameQueryWrittenBackDoesNotSkipToTheNextMatch() throws {
        try write("alpha beta gamma\\r\\nBeta again")
        viewModel.startSearch()
        viewModel.updateSearchQuery("beta")
        spin(1)

        viewModel.updateSearchQuery("beta")
        spin(1)

        XCTAssertEqual(viewModel.searchSummary, "1 of 2")
    }

    func testQueryWithoutMatchesReportsNoResults() throws {
        try write("alpha beta gamma")
        viewModel.startSearch()

        viewModel.updateSearchQuery("zzz")
        spin(1)

        XCTAssertEqual(viewModel.searchSummary, "No results")
    }

    func testStartSearchPutsTheKeyboardInTheSearchField() {
        viewModel.startSearch()
        spin(1)

        let fieldEditor = window.firstResponder as? NSTextView
        XCTAssertNotNil(fieldEditor, "first responder is \(String(describing: window.firstResponder))")
        XCTAssertTrue(fieldEditor?.delegate is NSTextField)
    }

    func testEndSearchGivesTheKeyboardBackToTheTerminal() {
        viewModel.startSearch()
        spin(1)

        viewModel.endSearch()
        spin(1)

        XCTAssertTrue(window.firstResponder === viewModel.webView)
    }
}

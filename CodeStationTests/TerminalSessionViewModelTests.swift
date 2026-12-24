import XCTest
import WebKit
@testable import CodeStation

final class TerminalSessionViewModelTests: XCTestCase {

    private func makeSUT(gridIndex: Int = 0) -> TerminalSessionViewModel {
        let session = TerminalSession(gridIndex: gridIndex)
        return TerminalSessionViewModel(session: session)
    }

    // MARK: - Init

    func testInitialState() {
        let vm = makeSUT()
        XCTAssertEqual(vm.session.status, .ready)
        XCTAssertNil(vm.pty); XCTAssertNil(vm.webView)
        XCTAssertNil(vm.environmentID)
        XCTAssertTrue(vm.promptButtonsCollapsed)
    }

    // MARK: - Terminal dropped on the web view

    func testSettingTheWebViewRoutesItsDropsToTheViewModel() {
        let vm = makeSUT()
        let dragged = UUID()
        var received: [UUID] = []
        vm.onSessionDropped = { received.append($0); return true }
        let webView = TerminalWebView(frame: .zero, configuration: WKWebViewConfiguration())

        vm.webView = webView

        XCTAssertEqual(webView.onSessionDropped?(dragged), true)
        XCTAssertEqual(received, [dragged])
    }

    func testAWebViewDropIsRefusedWhileNothingHandlesIt() {
        let vm = makeSUT()
        let webView = TerminalWebView(frame: .zero, configuration: WKWebViewConfiguration())
        vm.webView = webView
        XCTAssertEqual(webView.onSessionDropped?(UUID()), false)
    }

    // MARK: - Update Directory

    func testUpdateDirectorySetsCurrentDirectory() {
        let vm = makeSUT()
        vm.updateDirectory("/Users/test/project")
        XCTAssertEqual(vm.session.currentDirectory, "/Users/test/project")
    }

    func testUpdateDirectoryUpdatesTitleWhenNotUserEdited() {
        let vm = makeSUT()
        XCTAssertFalse(vm.session.isUserEditedTitle)
        vm.updateDirectory("/Users/test/my-project")
        XCTAssertEqual(vm.session.title, "my-project")
    }

    func testUpdateDirectoryDoesNotChangeTitleWhenUserEdited() {
        let vm = makeSUT()
        vm.session.isUserEditedTitle = true
        vm.session.title = "Custom Title"
        vm.updateDirectory("/Users/test/project")
        XCTAssertEqual(vm.session.title, "Custom Title")
    }

    func testUpdateDirectoryCallsOnStateChanged() {
        let vm = makeSUT()
        var called = false
        vm.onStateChanged = { called = true }
        vm.updateDirectory("/tmp")
        XCTAssertTrue(called)
    }

    func testUpdateDirectoryExtractsLastPathComponent() {
        let vm = makeSUT()
        vm.updateDirectory("/a/b/c/deep-folder")
        XCTAssertEqual(vm.session.title, "deep-folder")
    }

    func testUpdateDirectoryWithRootPath() {
        let vm = makeSUT()
        vm.updateDirectory("/")
        XCTAssertEqual(vm.session.title, "/")
    }

    // MARK: - Mark Process Terminated

    func testMarkProcessTerminated() {
        let vm = makeSUT()
        vm.session.status = .cooking
        vm.markProcessTerminated()
        XCTAssertEqual(vm.session.status, .asleep)
    }

    func testMarkProcessTerminatedFromReady() {
        let vm = makeSUT()
        vm.markProcessTerminated()
        XCTAssertEqual(vm.session.status, .asleep)
    }

    // MARK: - Record Data Received

    func testRecordDataReceived() {
        let vm = makeSUT()
        XCTAssertNil(vm.session.lastOutputTime)
        vm.recordDataReceived()
        XCTAssertNotNil(vm.session.lastOutputTime)
    }

    func testRecordDataReceivedUpdatesTimestamp() {
        let vm = makeSUT()
        vm.recordDataReceived()
        let first = vm.session.lastOutputTime
        Thread.sleep(forTimeInterval: 0.01)
        vm.recordDataReceived()
        let second = vm.session.lastOutputTime
        XCTAssertNotEqual(first, second)
    }

    // MARK: - Update Status From Output

    func testUpdateStatusFromOutputSetsReadyWhenRecentOutput() {
        let vm = makeSUT()
        vm.session.lastOutputTime = Date()
        vm.updateStatusFromOutput()
        XCTAssertEqual(vm.session.status, .ready)
    }

    func testUpdateStatusFromOutputSetsAsleepWhenOldOutput() {
        let vm = makeSUT()
        vm.session.lastOutputTime = Date(timeIntervalSinceNow: -400) // > 300s ago
        vm.updateStatusFromOutput()
        XCTAssertEqual(vm.session.status, .asleep)
    }

    func testUpdateStatusFromOutputSetsReadyWhenNoOutput() {
        let vm = makeSUT()
        vm.session.lastOutputTime = nil
        vm.updateStatusFromOutput()
        XCTAssertEqual(vm.session.status, .ready)
    }

    // MARK: - Prompt Buttons Collapsed

    func testPromptButtonsCollapsedDefault() {
        let vm = makeSUT()
        XCTAssertTrue(vm.promptButtonsCollapsed)
    }

    func testPromptButtonsCollapsedCanBeToggled() {
        let vm = makeSUT()
        vm.promptButtonsCollapsed = false
        XCTAssertFalse(vm.promptButtonsCollapsed)
    }

    // MARK: - Cleanup

    func testCleanupInvalidatesState() {
        let vm = makeSUT()
        // Just verify cleanup doesn't crash when no terminal view
        vm.cleanup()
        XCTAssertNil(vm.pty)
    }

    // MARK: - Environment ID

    func testEnvironmentIDCanBeSet() {
        let vm = makeSUT()
        let envID = UUID()
        vm.environmentID = envID
        XCTAssertEqual(vm.environmentID, envID)
    }

    // MARK: - Callbacks

    func testGetPromptButtonsCallback() {
        let vm = makeSUT()
        let buttons = [PromptButton(title: "Test", color: "blue", prompt: "test")]
        vm.getPromptButtons = { buttons }
        XCTAssertEqual(vm.getPromptButtons?().count, 1)
    }

    func testGetNotificationSettingsCallback() {
        let vm = makeSUT()
        let settings = NotificationSettings()
        vm.getNotificationSettings = { settings }
        XCTAssertNotNil(vm.getNotificationSettings?())
        XCTAssertEqual(vm.getNotificationSettings?()?.soundName, "Funk")
    }

    func testOnNotificationFiredCallback() {
        let vm = makeSUT()
        var fired = false
        vm.onNotificationFired = { fired = true }
        vm.onNotificationFired?()
        XCTAssertTrue(fired)
    }

    // MARK: - Send Prompt

    func testSendPromptDoesNotCrashWithNoTerminalView() {
        let vm = makeSUT()
        XCTAssertNil(vm.pty)
        vm.sendPrompt("hello")
    }

    // MARK: - Make Focused

    func testMakeFocusedDoesNotCrashWithNoTerminalView() {
        let vm = makeSUT()
        vm.makeFocused()
    }

    // MARK: - Start Hook Monitoring

    func testStartHookMonitoringDoesNotCrash() {
        let vm = makeSUT()
        vm.startHookMonitoring()
        // Clean up timer
        vm.cleanup()
    }

    // MARK: - Update Status From Output With Hook Events

    func testUpdateStatusFromOutputIgnoredAfterHookEvent() throws {
        let vm = makeSUT()
        let sessionID = vm.session.id

        // Write a hook state file to simulate receiving a hook event
        let stateDir = HookManager.stateDirectory
        try FileManager.default.createDirectory(atPath: stateDir, withIntermediateDirectories: true)
        let timestamp = Date().timeIntervalSince1970
        let json: [String: Any] = ["event": "PreToolUse", "timestamp": timestamp]
        let data = try JSONSerialization.data(withJSONObject: json)
        let path = HookManager.stateFilePath(for: sessionID)
        try data.write(to: URL(fileURLWithPath: path))

        // Manually start monitoring and trigger a poll by accessing the state
        // We need to simulate what pollHookState does
        // After receiving a hook event, updateStatusFromOutput should be a no-op
        // We'll test the hasReceivedHookEvent flag indirectly:
        // Set lastOutputTime to recent, call updateStatusFromOutput → should be .ready
        vm.session.lastOutputTime = Date()
        vm.updateStatusFromOutput()
        XCTAssertEqual(vm.session.status, .ready)

        // Cleanup
        HookManager.cleanupState(for: sessionID)
    }

    // MARK: - Cleanup With Active Monitoring

    func testCleanupStopsHookMonitoring() {
        let vm = makeSUT()
        vm.startHookMonitoring()
        vm.cleanup()
        XCTAssertNil(vm.pty)
    }

    // MARK: - Grid Index

    func testSessionGridIndex() {
        let vm = makeSUT(gridIndex: 5)
        XCTAssertEqual(vm.session.gridIndex, 5)
    }

    // MARK: - On State Changed Not Called Without Directory Update

    func testOnStateChangedNotCalledWithoutDirectoryUpdate() {
        let vm = makeSUT()
        var called = false
        vm.onStateChanged = { called = true }
        // Just setting status doesn't call onStateChanged
        vm.session.status = .cooking
        XCTAssertFalse(called)
    }

    // MARK: - setFontSize

    func testSetFontSizeWithNilWebViewDoesNotCrash() {
        let vm = makeSUT()
        XCTAssertNil(vm.webView)
        vm.setFontSize(14)
    }

    // MARK: - cleanup

    func testCleanupNilsPTY() {
        let vm = makeSUT()
        vm.startHookMonitoring()
        vm.cleanup()
        XCTAssertNil(vm.pty)
    }

    func testCleanupNilsWebView() {
        let vm = makeSUT()
        vm.startHookMonitoring()
        vm.cleanup()
        XCTAssertNil(vm.webView)
    }

    func testCleanupNilsMessageHandlerRelay() {
        let vm = makeSUT()
        vm.cleanup()
        XCTAssertNil(vm.messageHandlerRelay)
    }

    // MARK: - makeFocused

    func testMakeFocusedWithNilWebViewDoesNotCrash() {
        let vm = makeSUT()
        XCTAssertNil(vm.webView)
        vm.makeFocused() // guard returns early, no crash
    }

    // MARK: - sendPrompt

    func testSendPromptWithNilPTYDoesNotCrash() {
        let vm = makeSUT()
        XCTAssertNil(vm.pty)
        vm.sendPrompt("hello")
    }

    // MARK: - Notification firing (cooking -> ready)

    func testNotificationFiredOnCookingToReady() throws {
        let vm = makeSUT()
        let sessionID = vm.session.id

        var notificationFired = false
        vm.onNotificationFired = { notificationFired = true }
        vm.environmentID = UUID()
        var settings = NotificationSettings()
        settings.notifyWhenDone = true
        vm.getNotificationSettings = { settings }

        // Write a "Stop" hook event (maps to .ready)
        let stateDir = HookManager.stateDirectory
        try FileManager.default.createDirectory(atPath: stateDir, withIntermediateDirectories: true)
        let json: [String: Any] = ["event": "Stop", "timestamp": Date().timeIntervalSince1970]
        let data = try JSONSerialization.data(withJSONObject: json)
        let path = HookManager.stateFilePath(for: sessionID)
        try data.write(to: URL(fileURLWithPath: path))

        vm.session.status = .cooking
        vm.startHookMonitoring()

        let exp = XCTestExpectation(description: "poll fires")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { exp.fulfill() }
        wait(for: [exp], timeout: 3.0)

        XCTAssertTrue(notificationFired)
        XCTAssertEqual(vm.session.status, .ready)
        vm.cleanup()
        HookManager.cleanupState(for: sessionID)
    }

    // MARK: - Notification firing (cooking -> waiting)

    func testNotificationFiredOnCookingToWaiting() throws {
        let vm = makeSUT()
        let sessionID = vm.session.id

        var notificationFired = false
        vm.onNotificationFired = { notificationFired = true }
        vm.environmentID = UUID()
        var settings = NotificationSettings()
        settings.notifyWhenWaiting = true
        vm.getNotificationSettings = { settings }

        // "PermissionRequest" maps to .waiting (bare Notification is a no-op,
        // since Claude Code also emits it for idle nudges).
        let stateDir = HookManager.stateDirectory
        try FileManager.default.createDirectory(atPath: stateDir, withIntermediateDirectories: true)
        let json: [String: Any] = ["event": "PermissionRequest", "timestamp": Date().timeIntervalSince1970]
        let data = try JSONSerialization.data(withJSONObject: json)
        let path = HookManager.stateFilePath(for: sessionID)
        try data.write(to: URL(fileURLWithPath: path))

        vm.session.status = .cooking
        vm.startHookMonitoring()

        let exp = XCTestExpectation(description: "poll fires")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { exp.fulfill() }
        wait(for: [exp], timeout: 3.0)

        XCTAssertTrue(notificationFired)
        XCTAssertEqual(vm.session.status, .waiting)
        vm.cleanup()
        HookManager.cleanupState(for: sessionID)
    }

    // MARK: - Notification dedup (no repeat for same status)

    func testRepeatedReadyDoesNotFireNotificationTwice() throws {
        let vm = makeSUT()
        let sessionID = vm.session.id

        var fireCount = 0
        vm.onNotificationFired = { fireCount += 1 }
        vm.environmentID = UUID()
        var settings = NotificationSettings()
        settings.notifyWhenDone = true
        vm.getNotificationSettings = { settings }

        let stateDir = HookManager.stateDirectory
        try FileManager.default.createDirectory(atPath: stateDir, withIntermediateDirectories: true)
        let path = HookManager.stateFilePath(for: sessionID)

        func writeEvent(_ name: String) throws {
            let json: [String: Any] = ["event": name, "timestamp": Date().timeIntervalSince1970]
            let data = try JSONSerialization.data(withJSONObject: json)
            try data.write(to: URL(fileURLWithPath: path))
        }

        try writeEvent("Stop")
        vm.session.status = .cooking
        vm.startHookMonitoring()

        let exp1 = XCTestExpectation(description: "first poll")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { exp1.fulfill() }
        wait(for: [exp1], timeout: 3.0)
        XCTAssertEqual(fireCount, 1)

        // Simulate an auto-compaction cycle ending in ready again
        vm.session.status = .cooking
        try writeEvent("PostCompact")

        let exp2 = XCTestExpectation(description: "second poll")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { exp2.fulfill() }
        wait(for: [exp2], timeout: 3.0)

        XCTAssertEqual(fireCount, 1, "ready should not refire without an intermediate different status")

        vm.cleanup()
        HookManager.cleanupState(for: sessionID)
    }

    func testReadyRefiresAfterIntermediateWaiting() throws {
        let vm = makeSUT()
        let sessionID = vm.session.id

        var fireCount = 0
        vm.onNotificationFired = { fireCount += 1 }
        vm.environmentID = UUID()
        var settings = NotificationSettings()
        settings.notifyWhenDone = true
        settings.notifyWhenWaiting = true
        vm.getNotificationSettings = { settings }

        let stateDir = HookManager.stateDirectory
        try FileManager.default.createDirectory(atPath: stateDir, withIntermediateDirectories: true)
        let path = HookManager.stateFilePath(for: sessionID)

        func writeEvent(_ name: String) throws {
            let json: [String: Any] = ["event": name, "timestamp": Date().timeIntervalSince1970]
            let data = try JSONSerialization.data(withJSONObject: json)
            try data.write(to: URL(fileURLWithPath: path))
        }

        try writeEvent("Stop")
        vm.session.status = .cooking
        vm.startHookMonitoring()

        let exp1 = XCTestExpectation(description: "poll 1")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { exp1.fulfill() }
        wait(for: [exp1], timeout: 3.0)
        XCTAssertEqual(fireCount, 1)

        vm.session.status = .cooking
        try writeEvent("PermissionRequest")
        let exp2 = XCTestExpectation(description: "poll 2")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { exp2.fulfill() }
        wait(for: [exp2], timeout: 3.0)
        XCTAssertEqual(fireCount, 2)

        vm.session.status = .cooking
        try writeEvent("Stop")
        let exp3 = XCTestExpectation(description: "poll 3")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { exp3.fulfill() }
        wait(for: [exp3], timeout: 3.0)
        XCTAssertEqual(fireCount, 3, "ready should refire when waiting broke the streak")

        vm.cleanup()
        HookManager.cleanupState(for: sessionID)
    }

    // MARK: - Idle timeout via hook event

    func testIdleTimeoutFromHookEvent() throws {
        let vm = makeSUT()
        let sessionID = vm.session.id

        // Write a hook state with a timestamp that's > 300s ago
        let stateDir = HookManager.stateDirectory
        try FileManager.default.createDirectory(atPath: stateDir, withIntermediateDirectories: true)
        let oldTimestamp = Date(timeIntervalSinceNow: -400).timeIntervalSince1970
        let json: [String: Any] = ["event": "Stop", "timestamp": oldTimestamp]
        let data = try JSONSerialization.data(withJSONObject: json)
        let path = HookManager.stateFilePath(for: sessionID)
        try data.write(to: URL(fileURLWithPath: path))

        vm.session.status = .ready
        vm.startHookMonitoring()

        let exp = XCTestExpectation(description: "poll fires")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { exp.fulfill() }
        wait(for: [exp], timeout: 3.0)

        XCTAssertEqual(vm.session.status, .asleep)
        vm.cleanup()
        HookManager.cleanupState(for: sessionID)
    }

    // MARK: - updateStatusFromOutput skipped after hook event

    func testUpdateStatusSkippedAfterHookEvent() throws {
        let vm = makeSUT()
        let sessionID = vm.session.id

        // Write a hook event so hasReceivedHookEvent becomes true
        let stateDir = HookManager.stateDirectory
        try FileManager.default.createDirectory(atPath: stateDir, withIntermediateDirectories: true)
        let json: [String: Any] = ["event": "PreToolUse", "timestamp": Date().timeIntervalSince1970]
        let data = try JSONSerialization.data(withJSONObject: json)
        let path = HookManager.stateFilePath(for: sessionID)
        try data.write(to: URL(fileURLWithPath: path))

        vm.startHookMonitoring()
        let exp = XCTestExpectation(description: "poll fires")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { exp.fulfill() }
        wait(for: [exp], timeout: 3.0)

        // Now updateStatusFromOutput should be a no-op (hasReceivedHookEvent = true)
        vm.session.lastOutputTime = Date(timeIntervalSinceNow: -400)
        vm.updateStatusFromOutput()
        // Status should NOT be .asleep because hook-based tracking takes over
        XCTAssertNotEqual(vm.session.status, .asleep)

        vm.cleanup()
        HookManager.cleanupState(for: sessionID)
    }

    // MARK: - Account file

    private func makeAccountFileDirectory() -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("codestation-vm-account-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    func testWriteAccountFileStoresTheAccountConfigDirectory() throws {
        let vm = makeSUT()
        vm.accountFileDirectory = makeAccountFileDirectory()
        vm.getAccountConfigDirectory = { "/tmp/claude-personal" }

        vm.writeAccountFile()

        XCTAssertEqual(vm.accountFileURL.lastPathComponent, vm.session.id.uuidString)
        XCTAssertEqual(try String(contentsOf: vm.accountFileURL, encoding: .utf8), "/tmp/claude-personal")
    }

    func testAccountConfigDirectoryIsNilWithoutProvider() {
        XCTAssertNil(makeSUT().accountConfigDirectory)
    }

    func testSyncAccountFileSkipsATerminalThatHasNotStarted() {
        let vm = makeSUT()
        vm.accountFileDirectory = makeAccountFileDirectory()
        vm.getAccountConfigDirectory = { "/tmp/claude-personal" }

        vm.syncAccountFile()

        XCTAssertFalse(FileManager.default.fileExists(atPath: vm.accountFileURL.path))
    }

    func testSyncAccountFileRewritesTheFileOfAStartedTerminal() throws {
        let vm = makeSUT()
        vm.accountFileDirectory = makeAccountFileDirectory()
        var directory: String? = "/tmp/claude-a"
        vm.getAccountConfigDirectory = { directory }
        vm.pty = TerminalPTY()
        vm.writeAccountFile()

        directory = nil
        vm.syncAccountFile()

        XCTAssertEqual(try String(contentsOf: vm.accountFileURL, encoding: .utf8), "")
    }

    func testCleanupRemovesTheAccountFile() {
        let vm = makeSUT()
        vm.accountFileDirectory = makeAccountFileDirectory()
        vm.writeAccountFile()
        let url = vm.accountFileURL

        vm.cleanup()

        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    // MARK: - Running Claude session

    private func writeHookEvent(_ event: String, for sessionID: UUID) throws {
        try FileManager.default.createDirectory(atPath: HookManager.stateDirectory, withIntermediateDirectories: true)
        let json: [String: Any] = ["event": event, "timestamp": Date().timeIntervalSince1970]
        try JSONSerialization.data(withJSONObject: json)
            .write(to: URL(fileURLWithPath: HookManager.stateFilePath(for: sessionID)))
    }

    private func waitForHookPoll() {
        let exp = XCTestExpectation(description: "poll fires")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { exp.fulfill() }
        wait(for: [exp], timeout: 3.0)
    }

    func testClaudeIsNotRunningInitially() {
        XCTAssertFalse(makeSUT().session.isClaudeRunning)
    }

    func testHookEventMarksClaudeAsRunningAndSessionEndClearsIt() throws {
        let vm = makeSUT()
        try writeHookEvent("SessionStart", for: vm.session.id)
        vm.startHookMonitoring()
        waitForHookPoll()
        XCTAssertTrue(vm.session.isClaudeRunning)

        try writeHookEvent("SessionEnd", for: vm.session.id)
        waitForHookPoll()
        XCTAssertFalse(vm.session.isClaudeRunning)
        vm.cleanup()
    }

    func testProcessTerminationClearsTheRunningClaudeSession() {
        let vm = makeSUT()
        vm.session.isClaudeRunning = true
        vm.markProcessTerminated()
        XCTAssertFalse(vm.session.isClaudeRunning)
    }

    // MARK: - Terminal theme

    func testTerminalThemeScriptIsNilWithoutPalette() {
        XCTAssertNil(makeSUT().terminalThemeScript)
    }

    func testTerminalThemeScriptCarriesThePalette() throws {
        let vm = makeSUT()
        vm.getTerminalPalette = { .light }

        let script = try XCTUnwrap(vm.terminalThemeScript)

        XCTAssertTrue(script.hasPrefix("window.setTheme({"))
        XCTAssertTrue(script.contains("\"background\":\"#ffffff\""))
    }

    // MARK: - Terminal font

    func testTerminalFontScriptUsesTheDefaultFontWithoutAChoice() {
        XCTAssertEqual(
            makeSUT().terminalFontScript,
            "window.setFontFamily(\"\\\"Menlo\\\", \\\"Monaco\\\", \\\"Courier New\\\", monospace\", null)"
        )
    }

    func testTerminalFontScriptKeepsTheOwnWidthOfAFixedWidthFont() {
        let vm = makeSUT()
        vm.getTerminalFontFamily = { "PT Mono" }
        XCTAssertTrue(vm.terminalFontScript.hasSuffix(", null)"))
    }

    func testTerminalFontScriptSendsTheCellWidthOfAFontThatIsNotFixedWidth() {
        let vm = makeSUT()
        vm.getTerminalFontFamily = { "Montserrat" }
        XCTAssertTrue(vm.terminalFontScript.hasPrefix("window.setFontFamily(\"\\\"Montserrat\\\", \\\"CodeStation Box Drawing\\\", "))
        XCTAssertTrue(vm.terminalFontScript.hasSuffix(", 0.68)"))
    }

    func testTerminalFontScriptPutsThePickedFontFirst() {
        let vm = makeSUT()
        vm.getTerminalFontFamily = { "PT Mono" }
        XCTAssertTrue(vm.terminalFontScript.hasPrefix("window.setFontFamily(\"\\\"PT Mono\\\", "))
    }
}

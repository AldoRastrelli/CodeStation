import XCTest
import WebKit
@testable import CodeStation

final class MessageHandlerRelayTests: XCTestCase {

    // MARK: - Initial state

    func testRelayInitialCoordinatorIsNil() {
        let relay = MessageHandlerRelay()
        XCTAssertNil(relay.coordinator)
    }

    // MARK: - Weak coordinator reference

    func testRelayCoordinatorIsWeak() {
        let relay = MessageHandlerRelay()
        var coordinator: TerminalSessionView.Coordinator? = TerminalSessionView.Coordinator()
        relay.coordinator = coordinator
        XCTAssertNotNil(relay.coordinator)
        coordinator = nil
        XCTAssertNil(relay.coordinator)
    }

    func testRelayCoordinatorCanBeReassigned() {
        let relay = MessageHandlerRelay()
        let c1 = TerminalSessionView.Coordinator()
        let c2 = TerminalSessionView.Coordinator()
        relay.coordinator = c1
        XCTAssertTrue(relay.coordinator === c1)
        relay.coordinator = c2
        XCTAssertTrue(relay.coordinator === c2)
    }
}

final class TerminalWebViewTests: XCTestCase {

    private func makeWebView() -> TerminalWebView {
        TerminalWebView(frame: .zero, configuration: WKWebViewConfiguration())
    }

    // MARK: - Instantiation

    func testTerminalWebViewCanBeInstantiated() {
        let webView = makeWebView()
        XCTAssertNotNil(webView)
    }

    func testTerminalWebViewIsWKWebView() {
        let webView = makeWebView()
        XCTAssertTrue(webView is WKWebView)
    }

    // MARK: - Dropping a dragged terminal

    private func makePasteboard(string: String?) -> NSPasteboard {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("codestation-tests-\(UUID().uuidString)"))
        pasteboard.clearContents()
        if let string {
            pasteboard.setString(string, forType: .string)
        }
        addTeardownBlock { pasteboard.releaseGlobally() }
        return pasteboard
    }

    func testRegistersOnlyForTheSessionDragType() {
        XCTAssertEqual(makeWebView().registeredDraggedTypes, [.string])
    }

    func testWebKitCannotChangeTheRegisteredTypes() {
        let webView = makeWebView()
        webView.registerForDraggedTypes([.fileURL, .URL])
        XCTAssertEqual(webView.registeredDraggedTypes, [.string])
        webView.unregisterDraggedTypes()
        XCTAssertEqual(webView.registeredDraggedTypes, [.string])
    }

    func testDraggedSessionIDReadsAUUIDString() {
        let sessionID = UUID()
        XCTAssertEqual(TerminalWebView.draggedSessionID(on: makePasteboard(string: sessionID.uuidString)), sessionID)
    }

    func testDraggedSessionIDIgnoresOtherText() {
        XCTAssertNil(TerminalWebView.draggedSessionID(on: makePasteboard(string: "ls -la")))
        XCTAssertNil(TerminalWebView.draggedSessionID(on: makePasteboard(string: nil)))
    }

    func testOffersToMoveADraggedSession() {
        let webView = makeWebView()
        webView.onSessionDropped = { _ in true }
        XCTAssertEqual(webView.sessionDragOperation(for: makePasteboard(string: UUID().uuidString)), .move)
    }

    func testOffersNothingWhileNobodyHandlesTheDrop() {
        let webView = makeWebView()
        XCTAssertEqual(webView.sessionDragOperation(for: makePasteboard(string: UUID().uuidString)), [])
    }

    func testOffersNothingForADragWithoutText() {
        let webView = makeWebView()
        webView.onSessionDropped = { _ in true }
        XCTAssertEqual(webView.sessionDragOperation(for: makePasteboard(string: nil)), [])
    }

    func testAcceptingADropHandsOverTheDraggedSession() {
        let webView = makeWebView()
        let sessionID = UUID()
        var received: [UUID] = []
        webView.onSessionDropped = { received.append($0); return true }

        XCTAssertTrue(webView.acceptSessionDrop(from: makePasteboard(string: sessionID.uuidString)))
        XCTAssertEqual(received, [sessionID])
    }

    func testAcceptingADropReportsARefusal() {
        let webView = makeWebView()
        webView.onSessionDropped = { _ in false }
        XCTAssertFalse(webView.acceptSessionDrop(from: makePasteboard(string: UUID().uuidString)))
        XCTAssertFalse(webView.acceptSessionDrop(from: makePasteboard(string: "ls -la")))
    }

    // MARK: - performKeyEquivalent with non-arrow keys

    func testPerformKeyEquivalentWithNonArrowKeyDoesNotCrash() {
        let webView = makeWebView()
        guard let event = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [.command, .shift],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "a",
            charactersIgnoringModifiers: "a",
            isARepeat: false,
            keyCode: 0
        ) else { return }
        _ = webView.performKeyEquivalent(with: event)
    }

    func testPerformKeyEquivalentWithCommandOnlyDoesNotCrash() {
        let webView = makeWebView()
        guard let event = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [.command],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "n",
            charactersIgnoringModifiers: "n",
            isARepeat: false,
            keyCode: 45
        ) else { return }
        _ = webView.performKeyEquivalent(with: event)
    }

    // MARK: - performKeyEquivalent with Cmd+Shift+Arrow

    func testPerformKeyEquivalentWithCmdShiftLeftArrowDoesNotCrash() {
        let webView = makeWebView()
        let leftArrowChar = String(UnicodeScalar(NSLeftArrowFunctionKey)!)
        guard let event = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [.command, .shift],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: leftArrowChar,
            charactersIgnoringModifiers: leftArrowChar,
            isARepeat: false,
            keyCode: 123
        ) else { return }
        _ = webView.performKeyEquivalent(with: event)
    }

    func testPerformKeyEquivalentWithCmdShiftRightArrowDoesNotCrash() {
        let webView = makeWebView()
        let rightArrowChar = String(UnicodeScalar(NSRightArrowFunctionKey)!)
        guard let event = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [.command, .shift],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: rightArrowChar,
            charactersIgnoringModifiers: rightArrowChar,
            isARepeat: false,
            keyCode: 124
        ) else { return }
        _ = webView.performKeyEquivalent(with: event)
    }

    func testPerformKeyEquivalentWithCmdShiftUpArrowDoesNotCrash() {
        let webView = makeWebView()
        let upArrowChar = String(UnicodeScalar(NSUpArrowFunctionKey)!)
        guard let event = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [.command, .shift],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: upArrowChar,
            charactersIgnoringModifiers: upArrowChar,
            isARepeat: false,
            keyCode: 126
        ) else { return }
        _ = webView.performKeyEquivalent(with: event)
    }

    func testPerformKeyEquivalentWithCmdShiftDownArrowDoesNotCrash() {
        let webView = makeWebView()
        let downArrowChar = String(UnicodeScalar(NSDownArrowFunctionKey)!)
        guard let event = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [.command, .shift],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: downArrowChar,
            charactersIgnoringModifiers: downArrowChar,
            isARepeat: false,
            keyCode: 125
        ) else { return }
        _ = webView.performKeyEquivalent(with: event)
    }
}

final class TerminalSessionViewCoordinatorTests: XCTestCase {

    // MARK: - Coordinator init

    func testCoordinatorCanBeInstantiated() {
        let coordinator = TerminalSessionView.Coordinator()
        XCTAssertNotNil(coordinator)
    }

    func testCoordinatorInitialWebViewIsNil() {
        let coordinator = TerminalSessionView.Coordinator()
        XCTAssertNil(coordinator.webView)
    }

    func testCoordinatorInitialViewModelIsNil() {
        let coordinator = TerminalSessionView.Coordinator()
        XCTAssertNil(coordinator.viewModel)
    }

    // MARK: - adoptExistingPTY

    func testAdoptExistingPTYWithNilDoesNotCrash() {
        let coordinator = TerminalSessionView.Coordinator()
        coordinator.adoptExistingPTY(nil)
    }

    func testAdoptExistingPTYUpdatesPTYCallbacks() {
        let coordinator = TerminalSessionView.Coordinator()
        let session = TerminalSession(gridIndex: 0)
        let vm = TerminalSessionViewModel(session: session)
        coordinator.viewModel = vm

        let pty = TerminalPTY()
        coordinator.adoptExistingPTY(pty)
        // After adoption, the PTY has new callbacks - verify no crash when triggered
        pty.onOutput?(Data("test".utf8))
        pty.onTerminated?(0)
    }
}

import XCTest
import SnapshotTesting
import SwiftUI
import WebKit
@testable import CodeStation

final class BoardViewSnapshotTests: XCTestCase {
    func testEmptyState() {
        let boardVM = BoardViewModel()
        let view = BoardView(viewModel: boardVM, environmentName: "Test Environment", onRename: { _ in })
        let controller = NSHostingController(rootView: view)
        controller.view.frame = NSRect(x: 0, y: 0, width: 600, height: 400)
        assertSnapshot(of: controller, as: .image)
    }

    func testToolbarWithSessions() {
        let boardVM = BoardViewModel()
        boardVM.addSession()
        boardVM.addSession()
        let view = BoardView(viewModel: boardVM, environmentName: "My Project", onRename: { _ in })
        let controller = NSHostingController(rootView: view)
        controller.view.frame = NSRect(x: 0, y: 0, width: 600, height: 400)
        assertSnapshot(of: controller, as: .image)
    }

    func testLongEnvironmentName() {
        let boardVM = BoardViewModel()
        boardVM.addSession()
        let view = BoardView(
            viewModel: boardVM,
            environmentName: "Very Long Environment Name That Might Overflow",
            onRename: { _ in }
        )
        let controller = NSHostingController(rootView: view)
        controller.view.frame = NSRect(x: 0, y: 0, width: 600, height: 400)
        assertSnapshot(of: controller, as: .image)
    }

    // MARK: - Drop targets across stacked boards

    private func containsDropTarget(_ view: NSView) -> Bool {
        !view.registeredDraggedTypes.isEmpty || view.subviews.contains(where: containsDropTarget)
    }

    private func containsTerminalWebView(_ view: NSView) -> Bool {
        view is TerminalWebView || view.subviews.contains(where: containsTerminalWebView)
    }

    func testSelectedBoardDropTargetsSitAboveHiddenBoardTerminals() {
        let selected = Environment(name: "Selected", sortOrder: 0)
        let hidden = Environment(name: "Hidden", sortOrder: 1)
        let selectedBoard = BoardViewModel()
        for _ in 0..<5 { selectedBoard.addSession() }
        let hiddenBoard = BoardViewModel()
        hiddenBoard.addSession()
        let boards = [selected.id: selectedBoard, hidden.id: hiddenBoard]

        let stack = EnvironmentBoardsStack(
            environments: [selected, hidden],
            selectedEnvironmentID: selected.id,
            boardViewModel: { boards[$0.id]! },
            onRename: { _, _ in }
        )
        let hosting = NSHostingView(rootView: stack)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1200, height: 800),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.contentView = hosting
        window.orderFront(nil)
        RunLoop.main.run(until: Date().addingTimeInterval(1.5))
        hosting.layoutSubtreeIfNeeded()

        // The selected board has 5 terminals in a 3x2 grid, so its empty cell is
        // the bottom-right third. The hidden board is later in the stack and has
        // one full-width terminal whose web view covers that cell.
        let emptyCellCenter = NSPoint(x: hosting.bounds.width * 5 / 6, y: hosting.bounds.height * 3 / 4)
        let underPoint = hosting.subviews.enumerated().filter { $0.element.frame.contains(emptyCellCenter) }
        let dropTargetIndex = underPoint.last { containsDropTarget($0.element) }?.offset
        let hiddenTerminalIndex = underPoint.last { containsTerminalWebView($0.element) }?.offset

        XCTAssertNotNil(dropTargetIndex)
        XCTAssertNotNil(hiddenTerminalIndex)
        XCTAssertGreaterThan(
            dropTargetIndex ?? -1,
            hiddenTerminalIndex ?? .max,
            "AppKit finds drop targets from the topmost view down, so the selected board's empty cell must be above the hidden terminal"
        )
        window.orderOut(nil)
    }

    // MARK: - Where a dragged terminal can be dropped

    // AppKit offers a drag to the view under the pointer, then to its superviews.
    private func dragDestination(under view: NSView, in hosting: NSView) -> NSView? {
        let center = view.convert(NSPoint(x: view.bounds.midX, y: view.bounds.midY), to: nil)
        guard let container = hosting.superview else { return nil }
        var candidate = hosting.hitTest(container.convert(center, from: nil))
        while let current = candidate, current.registeredDraggedTypes.isEmpty {
            candidate = current.superview
        }
        return candidate
    }

    private func dropDestinationTypes(in view: NSView) -> [[NSPasteboard.PasteboardType]] {
        let own = view is TerminalWebView || view.registeredDraggedTypes.isEmpty ? [] : [view.registeredDraggedTypes]
        return own + view.subviews.flatMap(dropDestinationTypes)
    }

    func testATerminalDroppedOnAnotherTerminalsBodyIsTaken() throws {
        let board = BoardViewModel()
        for _ in 0..<4 { board.addSession() }
        let sessions = board.sessions.sorted { $0.gridIndex < $1.gridIndex }
        let (hosting, window) = hostInWindow(TerminalGridView(viewModel: board))
        defer { window.orderOut(nil) }

        let target = try XCTUnwrap(board.viewModel(for: sessions[1]).webView as? TerminalWebView)
        XCTAssertTrue(dragDestination(under: target, in: hosting) === target)

        let pasteboard = NSPasteboard(name: NSPasteboard.Name("codestation-tests-\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        pasteboard.setString(sessions[0].id.uuidString, forType: .string)
        XCTAssertEqual(target.sessionDragOperation(for: pasteboard), .move)
        XCTAssertTrue(target.acceptSessionDrop(from: pasteboard))
        XCTAssertEqual(sessions[0].gridIndex, 1)
        XCTAssertEqual(sessions[1].gridIndex, 0)
    }

    func testTerminalsInASingleRowAreDropTargets() throws {
        let board = BoardViewModel()
        for _ in 0..<3 { board.addSession() }
        let sessions = board.sessions.sorted { $0.gridIndex < $1.gridIndex }
        let (hosting, window) = hostInWindow(TerminalGridView(viewModel: board))
        defer { window.orderOut(nil) }

        XCTAssertEqual(dropDestinationTypes(in: hosting).count, 3, "one header drop destination per terminal")
        let target = try XCTUnwrap(board.viewModel(for: sessions[2]).webView as? TerminalWebView)
        XCTAssertTrue(dragDestination(under: target, in: hosting) === target)
    }

    func testSwappingTerminalsInASingleRowMovesTheirWebViews() {
        let board = BoardViewModel()
        for _ in 0..<3 { board.addSession() }
        let sessions = board.sessions.sorted { $0.gridIndex < $1.gridIndex }
        let (hosting, window) = hostInWindow(TerminalGridView(viewModel: board))
        defer { window.orderOut(nil) }

        let firstFrame = frame(of: board.viewModel(for: sessions[0]).webView, in: hosting)
        let lastFrame = frame(of: board.viewModel(for: sessions[2]).webView, in: hosting)
        XCTAssertNotNil(firstFrame)
        XCTAssertNotNil(lastFrame)
        XCTAssertNotEqual(firstFrame, lastFrame)

        XCTAssertEqual(board.viewModel(for: sessions[2]).onSessionDropped?(sessions[0].id), true)
        RunLoop.main.run(until: Date().addingTimeInterval(1.0))
        hosting.layoutSubtreeIfNeeded()

        XCTAssertEqual(frame(of: board.viewModel(for: sessions[0]).webView, in: hosting), lastFrame)
        XCTAssertEqual(frame(of: board.viewModel(for: sessions[2]).webView, in: hosting), firstFrame)
    }

    // MARK: - Swapping terminals moves their web views

    private func hostInWindow<V: View>(_ root: V) -> (NSHostingView<V>, NSWindow) {
        let hosting = NSHostingView(rootView: root)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1200, height: 800),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.contentView = hosting
        window.orderFront(nil)
        RunLoop.main.run(until: Date().addingTimeInterval(1.5))
        hosting.layoutSubtreeIfNeeded()
        return (hosting, window)
    }

    private func frame(of webView: WKWebView?, in hosting: NSView) -> NSRect? {
        guard let webView, webView.isDescendant(of: hosting) else { return nil }
        return webView.convert(webView.bounds, to: hosting)
    }

    func testSwappingSessionsMovesTheirWebViews() {
        let board = BoardViewModel()
        for _ in 0..<4 { board.addSession() }
        let sessions = board.sessions.sorted { $0.gridIndex < $1.gridIndex }
        let first = sessions[0]
        let second = sessions[1]
        let (hosting, window) = hostInWindow(TerminalGridView(viewModel: board))
        defer { window.orderOut(nil) }

        let firstFrame = frame(of: board.viewModel(for: first).webView, in: hosting)
        let secondFrame = frame(of: board.viewModel(for: second).webView, in: hosting)
        XCTAssertNotNil(firstFrame)
        XCTAssertNotNil(secondFrame)
        XCTAssertNotEqual(firstFrame, secondFrame)

        XCTAssertTrue(board.swapSessions(sourceID: first.id, targetGridIndex: second.gridIndex))
        RunLoop.main.run(until: Date().addingTimeInterval(1.0))
        hosting.layoutSubtreeIfNeeded()

        XCTAssertEqual(frame(of: board.viewModel(for: first).webView, in: hosting), secondFrame)
        XCTAssertEqual(frame(of: board.viewModel(for: second).webView, in: hosting), firstFrame)
    }

    private func evaluate(_ script: String, in webView: WKWebView) -> Any? {
        var result: Any?
        let done = expectation(description: "js")
        webView.evaluateJavaScript(script) { value, _ in
            result = value
            done.fulfill()
        }
        wait(for: [done], timeout: 5)
        return result
    }

    private func waitForTerminalReady(_ webView: WKWebView) -> Int? {
        for _ in 0..<40 {
            if let rows = evaluate("typeof term === 'undefined' ? 0 : term.rows", in: webView) as? Int, rows > 1 {
                return rows
            }
            RunLoop.main.run(until: Date().addingTimeInterval(0.25))
        }
        return nil
    }

    func testSwappingSessionsDoesNotShrinkTheTerminal() throws {
        let board = BoardViewModel()
        for _ in 0..<4 { board.addSession() }
        let sessions = board.sessions.sorted { $0.gridIndex < $1.gridIndex }
        let (_, window) = hostInWindow(TerminalGridView(viewModel: board))
        defer { window.orderOut(nil) }

        let webView = try XCTUnwrap(board.viewModel(for: sessions[0]).webView)
        let rowsBefore = try XCTUnwrap(waitForTerminalReady(webView))
        _ = evaluate("window.__minRows = term.rows; term.onResize(function(s) { window.__minRows = Math.min(window.__minRows, s.rows); }); 0", in: webView)

        XCTAssertTrue(board.swapSessions(sourceID: sessions[0].id, targetGridIndex: sessions[1].gridIndex))
        RunLoop.main.run(until: Date().addingTimeInterval(1.5))

        let minRows = evaluate("window.__minRows", in: webView) as? Int
        XCTAssertEqual(minRows, rowsBefore, "the terminal was resized smaller while its web view moved cells")
        XCTAssertEqual(evaluate("term.rows", in: webView) as? Int, rowsBefore)
    }
    // MARK: - Closing a terminal keeps the others on screen

    private func assertTerminalsAreOnScreen(_ board: BoardViewModel, in hosting: NSView, file: StaticString = #filePath, line: UInt = #line) {
        for session in board.sessions {
            let sessionVM = board.viewModel(for: session)
            let rect = frame(of: sessionVM.webView, in: hosting)
            XCTAssertNotNil(rect, "\(board.sessions.count) left: the terminal at index \(session.gridIndex) lost its web view", file: file, line: line)
            XCTAssertGreaterThan(rect?.width ?? 0, 0, file: file, line: line)
            XCTAssertGreaterThan(rect?.height ?? 0, 0, file: file, line: line)
            XCTAssertNotNil(sessionVM.messageHandlerRelay?.coordinator, "\(board.sessions.count) left: the terminal at index \(session.gridIndex) lost its input and output", file: file, line: line)
        }
    }

    // Leaving the grid for the single row renumbers the terminals after the
    // closed one, and SwiftUI then builds hosts for them in the grid it is
    // about to remove.
    func testClosingTheFirstOfFourTerminalsKeepsTheOtherThreeOnScreen() {
        let board = BoardViewModel()
        for _ in 0..<4 { board.addSession() }
        let (hosting, window) = hostInWindow(TerminalGridView(viewModel: board))
        defer { window.orderOut(nil) }
        assertTerminalsAreOnScreen(board, in: hosting)

        board.removeSession(board.sessions.sorted { $0.gridIndex < $1.gridIndex }[0])
        RunLoop.main.run(until: Date().addingTimeInterval(1.0))
        hosting.layoutSubtreeIfNeeded()

        XCTAssertEqual(board.sessions.count, 3)
        assertTerminalsAreOnScreen(board, in: hosting)
    }

    func testClosingTerminalsOneByOneKeepsTheRestOnScreen() {
        let board = BoardViewModel()
        for _ in 0..<6 { board.addSession() }
        let (hosting, window) = hostInWindow(TerminalGridView(viewModel: board))
        defer { window.orderOut(nil) }

        while board.sessions.count > 1 {
            let sorted = board.sessions.sorted { $0.gridIndex < $1.gridIndex }
            board.removeSession(sorted[min(1, sorted.count - 1)])
            RunLoop.main.run(until: Date().addingTimeInterval(0.8))
            hosting.layoutSubtreeIfNeeded()
            assertTerminalsAreOnScreen(board, in: hosting)
        }
    }

    func testATerminalFillsItsCellAfterTheGridCollapsesToOneRow() throws {
        let board = BoardViewModel()
        for _ in 0..<4 { board.addSession() }
        let (hosting, window) = hostInWindow(TerminalGridView(viewModel: board))
        defer { window.orderOut(nil) }

        board.removeSession(board.sessions.sorted { $0.gridIndex < $1.gridIndex }[0])
        RunLoop.main.run(until: Date().addingTimeInterval(1.0))
        hosting.layoutSubtreeIfNeeded()

        let frames = try board.sessions.sorted { $0.gridIndex < $1.gridIndex }.map {
            try XCTUnwrap(frame(of: board.viewModel(for: $0).webView, in: hosting))
        }
        XCTAssertEqual(frames.count, 3)
        XCTAssertLessThan(frames[0].maxX, frames[1].minX + 1)
        XCTAssertLessThan(frames[1].maxX, frames[2].minX + 1)
        for rect in frames {
            XCTAssertGreaterThan(rect.height, hosting.bounds.height * 0.8)
        }
    }
}

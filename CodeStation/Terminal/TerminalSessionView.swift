import SwiftUI
import WebKit
import AppKit

/// WKWebView subclass that prevents WebKit from consuming Cmd+Shift+Arrow shortcuts.
/// WebKit treats these as text-selection key equivalents (extend selection to
/// line/document boundary) and handles them internally, so they never reach the
/// macOS menu bar. Overriding performKeyEquivalent lets the menu take priority.
///
/// It is also the drop target for a terminal dragged by its header. AppKit
/// offers a drag to the view under the pointer and then to its superviews.
/// SwiftUI's drop destinations are sibling views below the web view, so over
/// the terminal itself nothing else can take the drop.
class TerminalWebView: WKWebView {
    static let sessionDragTypes: [NSPasteboard.PasteboardType] = [.string]

    var onSessionDropped: ((UUID) -> Bool)?

    override init(frame frameRect: CGRect, configuration: WKWebViewConfiguration) {
        super.init(frame: frameRect, configuration: configuration)
        super.unregisterDraggedTypes()
        super.registerForDraggedTypes(Self.sessionDragTypes)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // WebKit registers the page for files, links and text. A terminal takes
    // none of those, only another terminal.
    override func registerForDraggedTypes(_ newTypes: [NSPasteboard.PasteboardType]) {}

    override func unregisterDraggedTypes() {}

    static func draggedSessionID(on pasteboard: NSPasteboard) -> UUID? {
        pasteboard.string(forType: .string).flatMap { UUID(uuidString: $0) }
    }

    // SwiftUI provides the dragged text lazily, so it is only read on the
    // drop and not on every pointer move.
    func sessionDragOperation(for pasteboard: NSPasteboard) -> NSDragOperation {
        onSessionDropped != nil && pasteboard.availableType(from: Self.sessionDragTypes) != nil ? .move : []
    }

    func acceptSessionDrop(from pasteboard: NSPasteboard) -> Bool {
        guard let sourceID = Self.draggedSessionID(on: pasteboard) else { return false }
        return onSessionDropped?(sourceID) ?? false
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        sessionDragOperation(for: sender.draggingPasteboard)
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        sessionDragOperation(for: sender.draggingPasteboard)
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {}

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        sessionDragOperation(for: sender.draggingPasteboard) != []
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        acceptSessionDrop(from: sender.draggingPasteboard)
    }

    override func concludeDragOperation(_ sender: NSDraggingInfo?) {}

    override func draggingEnded(_ sender: NSDraggingInfo) {}

    /// Shortcuts WebKit would keep for itself (extending the text selection,
    /// its own find) that belong to the app's menu.
    static func belongsToMenu(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags == [.command, .shift] {
            switch event.specialKey {
            case .leftArrow, .rightArrow, .upArrow, .downArrow:
                return true
            default:
                break
            }
        }
        let key = event.charactersIgnoringModifiers?.lowercased()
        let isFind = flags == [.command] && key == Constants.findKey
        let isFindAgain = (flags == [.command] || flags == [.command, .shift]) && key == Constants.findAgainKey
        return isFind || isFindAgain
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if Self.belongsToMenu(event), NSApp.mainMenu?.performKeyEquivalent(with: event) == true {
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    private enum Constants {
        static let findKey = "f"
        static let findAgainKey = "g"
    }
}

/// Stable WKScriptMessageHandler that WKWebView holds onto permanently.
/// It forwards messages to the current coordinator via a weak reference,
/// so updating the coordinator never requires removing/re-adding handlers.
class MessageHandlerRelay: NSObject, WKScriptMessageHandler {
    weak var coordinator: TerminalSessionView.Coordinator?

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        coordinator?.userContentController(userContentController, didReceive: message)
    }
}

/// The view SwiftUI owns for one place a terminal is shown in. The web view
/// outlives it and is handed from host to host.
final class TerminalHostView: NSView {
    weak var coordinator: TerminalSessionView.Coordinator?

    func mount(_ webView: WKWebView) {
        webView.frame = bounds
        addSubview(webView)
    }

    override func resizeSubviews(withOldSize oldSize: NSSize) {
        super.resizeSubviews(withOldSize: oldSize)
        for subview in subviews {
            subview.frame = bounds
        }
    }
}

/// The hosts SwiftUI has made for one terminal, oldest first. On a layout
/// change SwiftUI makes the new host before it removes the old one, and it
/// can make one that it discards in the same pass. A view has one superview,
/// so when the host holding the web view goes away the web view has to move
/// to the newest host that is left.
struct TerminalHostStack {
    private struct Entry {
        weak var host: TerminalHostView?
    }

    private var entries: [Entry] = []

    var newest: TerminalHostView? {
        entries.last { $0.host != nil }?.host
    }

    mutating func add(_ host: TerminalHostView) {
        remove(host)
        entries.append(Entry(host: host))
    }

    mutating func remove(_ host: TerminalHostView) {
        entries.removeAll { $0.host == nil || $0.host === host }
    }
}

struct TerminalSessionView: NSViewRepresentable {
    let viewModel: TerminalSessionViewModel

    func makeNSView(context: Context) -> TerminalHostView {
        let coordinator = context.coordinator
        coordinator.viewModel = viewModel

        let host = TerminalHostView()
        host.coordinator = coordinator
        viewModel.hosts.add(host)

        // The web view is made once and kept by the view model. Making a new
        // one on every layout change would restart the PTY and lose the
        // terminal's history.
        if viewModel.webView == nil {
            viewModel.webView = makeWebView()
        }
        Self.attach(viewModel, to: host)
        return host
    }

    func updateNSView(_ nsView: TerminalHostView, context: Context) {}

    static func dismantleNSView(_ nsView: TerminalHostView, coordinator: Coordinator) {
        guard let viewModel = coordinator.viewModel else { return }
        viewModel.hosts.remove(nsView)
        guard viewModel.webView?.superview === nsView, let next = viewModel.hosts.newest else { return }
        attach(viewModel, to: next)
    }

    /// Puts the terminal's web view in `host` and routes its messages and
    /// its PTY output to that host's coordinator.
    static func attach(_ viewModel: TerminalSessionViewModel, to host: TerminalHostView) {
        guard let webView = viewModel.webView, let coordinator = host.coordinator else { return }
        viewModel.messageHandlerRelay?.coordinator = coordinator
        coordinator.webView = webView
        coordinator.adoptExistingPTY(viewModel.pty)
        host.mount(webView)
    }

    private func makeWebView() -> WKWebView {
        let relay = MessageHandlerRelay()
        viewModel.messageHandlerRelay = relay

        let config = WKWebViewConfiguration()
        let contentController = WKUserContentController()
        for name in ["input", "resize", "osc7", "ready", "search"] {
            contentController.add(relay, name: name)
        }
        config.userContentController = contentController
        config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")

        let webView = TerminalWebView(frame: .zero, configuration: config)
        webView.setValue(false, forKey: "drawsBackground")

        if let htmlURL = Bundle.main.url(forResource: "terminal", withExtension: "html") {
            webView.loadFileURL(htmlURL, allowingReadAccessTo: htmlURL.deletingLastPathComponent())
        }

        return webView
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    // MARK: - Coordinator

    class Coordinator: NSObject, WKScriptMessageHandler {
        private enum Constants {
            static let statusTimerInterval: TimeInterval = 3.0
        }

        weak var webView: WKWebView?
        var viewModel: TerminalSessionViewModel?
        private var pty: TerminalPTY?
        private var statusTimer: Timer?

        override init() {
            super.init()
            statusTimer = Timer.scheduledTimer(
                withTimeInterval: Constants.statusTimerInterval,
                repeats: true
            ) { [weak self] _ in
                DispatchQueue.main.async { self?.viewModel?.updateStatusFromOutput() }
            }
        }

        deinit {
            statusTimer?.invalidate()
        }

        // MARK: WKScriptMessageHandler

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            switch message.name {
            case "ready":
                guard
                    let dict = message.body as? [String: Any],
                    let cols = dict["cols"] as? Int,
                    let rows = dict["rows"] as? Int
                else { return }
                startProcess(cols: UInt16(cols), rows: UInt16(rows))
                viewModel?.applyTerminalPalette()
                viewModel?.applyTerminalFont()
                // Apply per-terminal font size and give xterm.js DOM focus.
                if let size = viewModel?.fontSize {
                    webView?.evaluateJavaScript("window.setFontSize(\(size))") { _, _ in }
                }
                webView?.evaluateJavaScript("term.focus()") { _, _ in }

            case "input":
                if let text = message.body as? String {
                    let data = Data(text.utf8)
                    viewModel?.recordUserInput(data)
                    pty?.write(data)
                }

            case "resize":
                if let dict = message.body as? [String: Any],
                   let cols = dict["cols"] as? Int,
                   let rows = dict["rows"] as? Int {
                    pty?.resize(columns: UInt16(cols), rows: UInt16(rows))
                }

            case "osc7":
                if let raw = message.body as? String {
                    handleOSC7(raw)
                }

            case "search":
                if let dict = message.body as? [String: Any],
                   let index = dict["index"] as? Int,
                   let count = dict["count"] as? Int {
                    viewModel?.recordSearchResults(index: index, count: count)
                }

            default:
                break
            }
        }

        // MARK: PTY adoption (the web view moved to this coordinator's host)

        func adoptExistingPTY(_ pty: TerminalPTY?) {
            guard let pty = pty else { return }
            self.pty = pty
            pty.onOutput = { [weak self] data in
                self?.writeToTerminal(data)
                self?.viewModel?.recordDataReceived()
            }
            pty.onTerminated = { [weak self] _ in
                DispatchQueue.main.async { self?.viewModel?.markProcessTerminated() }
            }
        }

        // MARK: Process startup

        private func startProcess(cols: UInt16, rows: UInt16) {
            guard let viewModel = viewModel else { return }
            let session = viewModel.session
            let shell = ShellUtils.defaultShell()
            var env = ShellUtils.shellEnvironment()
            env.append("\(Strings.Shell.sessionEnvVar)=\(session.id.uuidString)")
            env.removeAll { $0.hasPrefix(Strings.Shell.termPrefix) }
            env.append("\(Strings.Shell.termPrefix)\(Strings.Shell.termValue)")
            env.removeAll { $0.hasPrefix(Strings.Shell.colorTermPrefix) }
            env.append("\(Strings.Shell.colorTermPrefix)\(Strings.Shell.colorTermValue)")

            viewModel.writeAccountFile()
            ShellUtils.applyAccount(
                configDirectory: viewModel.accountConfigDirectory,
                accountFilePath: viewModel.accountFileURL.path,
                to: &env
            )

            Self.installOSC7Hook(shell: shell, env: &env)

            let workingDir = session.currentDirectory ?? ShellUtils.homeDirectory()

            let newPTY = TerminalPTY()
            newPTY.onOutput = { [weak self] data in
                self?.writeToTerminal(data)
                self?.viewModel?.recordDataReceived()
            }
            newPTY.onTerminated = { [weak self] _ in
                DispatchQueue.main.async { self?.viewModel?.markProcessTerminated() }
            }
            newPTY.start(
                executable: shell,
                args: [Strings.Shell.loginFlag],
                environment: env,
                currentDirectory: workingDir,
                columns: cols,
                rows: rows
            )
            pty = newPTY
            viewModel.pty = newPTY
            viewModel.startHookMonitoring()
        }

        // MARK: Terminal I/O

        private func writeToTerminal(_ data: Data) {
            let base64 = data.base64EncodedString()
            webView?.evaluateJavaScript("window.termWrite('\(base64)')") { _, _ in }
        }

        // MARK: OSC 7

        private func handleOSC7(_ raw: String) {
            let path: String
            if let url = URL(string: raw), url.scheme == "file" {
                path = url.path
            } else {
                path = raw
            }
            guard !path.isEmpty else { return }
            DispatchQueue.main.async { [weak self] in
                self?.viewModel?.updateDirectory(path)
            }
        }

        // MARK: OSC 7 shell hook installation

        private static func installOSC7Hook(shell: String, env: inout [String]) {
            let tmpDir = FileManager.default.temporaryDirectory
                .appendingPathComponent(Strings.Shell.osc7TmpDir)
            try? FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)

            if shell.hasSuffix(Strings.Shell.zshSuffix) {
                let rc = ShellUtils.zshRC(realHome: ShellUtils.homeDirectory())
                let rcPath = tmpDir.appendingPathComponent(Strings.Shell.zshrcFilename)
                try? rc.write(to: rcPath, atomically: true, encoding: .utf8)
                env.removeAll { $0.hasPrefix(Strings.Shell.zdotdirPrefix) }
                env.append("\(Strings.Shell.zdotdirPrefix)\(tmpDir.path)")
            } else {
                let rc = ShellUtils.bashRC
                let rcPath = tmpDir.appendingPathComponent(Strings.Shell.bashrcFilename)
                try? rc.write(to: rcPath, atomically: true, encoding: .utf8)
                env.removeAll { $0.hasPrefix(Strings.Shell.bashEnvPrefix) }
                env.append("\(Strings.Shell.bashEnvPrefix)\(rcPath.path)")
                env.removeAll { $0.hasPrefix(Strings.Shell.envPrefix) }
                env.append("\(Strings.Shell.envPrefix)\(rcPath.path)")
            }
        }
    }
}

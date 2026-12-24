import SwiftUI

struct ContentView: View {
    private enum Constants {
        static let sidebarMinWidth: CGFloat = 160
        static let sidebarIdealWidth: CGFloat = 200
        static let sidebarMaxWidth: CGFloat = 300
        static let minWindowWidth: CGFloat = 800
        static let minWindowHeight: CGFloat = 500
        static let emptyStateSpacing: CGFloat = 12
        static let emptyIconSize: CGFloat = 40
        static let emptyTextSize: CGFloat = 15
    }

    @Bindable var viewModel: AppViewModel
    // The app's own Environment model hides SwiftUI's property wrapper.
    @SwiftUI.Environment(\.colorScheme) private var systemColorScheme
    @State private var showCloseTerminalConfirmation = false
    @State private var dontShowAgain = false

    private var isMoveBlockedAlertPresented: Binding<Bool> {
        Binding(
            get: { viewModel.blockedMoveMessage != nil },
            set: { if !$0 { viewModel.blockedMoveMessage = nil } }
        )
    }

    var body: some View {
        let appearance = viewModel.themeAppearance
        return themedContent(appearance)
            .environment(\.themeAppearance, appearance)
            .tint(appearance.accentColor)
            // The bar color is drawn under the toolbar by the detail column,
            // over a window that is transparent while the bars are glass.
            .toolbarBackground(.hidden, for: .windowToolbar)
            .background(SeeThroughWindow(isSeeThrough: appearance.isSeeThrough))
            .onChange(of: viewModel.themeID, initial: true) { _, themeID in
                // The whole app follows the theme, so the settings window,
                // menus and alerts match it too. No chosen theme means the
                // system appearance stays in charge.
                NSApp.appearance = themeID == nil ? nil : NSAppearance(named: viewModel.theme.isDark ? .darkAqua : .aqua)
            }
            .onChange(of: systemColorScheme) {
                viewModel.applyTerminalPalette()
            }
    }

    private var settingsButton: some View {
        Button {
            SettingsWindowController.show(viewModel: viewModel)
        } label: {
            Label(Strings.Settings.windowTitle, systemImage: Strings.Icons.account)
                .labelStyle(.titleAndIcon)
                .fontWeight(.semibold)
                .foregroundStyle(viewModel.themeAppearance.accentColor)
        }
        .buttonStyle(BarButtonStyle())
        .help(Strings.Settings.windowTitle)
    }

    @ViewBuilder
    private var detail: some View {
        if viewModel.environments.isEmpty {
            VStack(spacing: Constants.emptyStateSpacing) {
                Image(systemName: Strings.Icons.grid)
                    .font(.system(size: Constants.emptyIconSize))
                    .foregroundStyle(.secondary)
                Text(Strings.Environments.noEnvironments)
                    .font(.system(size: Constants.emptyTextSize))
                    .foregroundStyle(.secondary)
                Button(Strings.Environments.createEnvironment) {
                    viewModel.addEnvironment()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if viewModel.selectedEnvironment == nil {
            VStack(spacing: Constants.emptyStateSpacing) {
                Text(Strings.Environments.selectEnvironment)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            EnvironmentBoardsStack(
                environments: viewModel.environments,
                selectedEnvironmentID: viewModel.selectedEnvironmentID,
                boardViewModel: { viewModel.boardViewModel(for: $0) },
                onRename: { env, newName in viewModel.renameEnvironment(env, to: newName) }
            )
        }
    }

    private func themedContent(_ appearance: ThemeAppearance) -> some View {
        NavigationSplitView {
            SidebarView(viewModel: viewModel)
                .scrollContentBackground(.hidden)
                .background {
                    appearance.sidebarColor
                        .ignoresSafeArea()
                }
                .navigationSplitViewColumnWidth(min: Constants.sidebarMinWidth, ideal: Constants.sidebarIdealWidth, max: Constants.sidebarMaxWidth)
        } detail: {
            detail
                // Not under the leading edge: on macOS 26 and later the sidebar
                // floats over the detail column and would show this color
                // instead of what is behind the window.
                .background(appearance.windowColor, ignoresSafeAreaEdges: [.bottom, .trailing])
                .background {
                    appearance.barColor
                        .ignoresSafeArea(edges: [.top, .trailing])
                }
        }
        .toolbar {
            // macOS 26 and later wrap each toolbar item in glass, which would
            // draw a second pill around the gray one.
            if #available(macOS 26.0, *) {
                ToolbarItem(placement: .automatic) { settingsButton }
                    .sharedBackgroundVisibility(.hidden)
            } else {
                ToolbarItem(placement: .automatic) { settingsButton }
            }
        }
        .frame(minWidth: Constants.minWindowWidth, minHeight: Constants.minWindowHeight)
        .onChange(of: showCloseTerminalConfirmation) { _, isOpen in
            viewModel.isModalOpen = isOpen
        }
        .sheet(isPresented: $showCloseTerminalConfirmation) {
            VStack(spacing: 16) {
                Text(Strings.Terminals.closeTerminalTitle)
                    .font(.headline)

                Text(Strings.Terminals.closeConfirmation(viewModel.focusedTerminalTitle ?? ""))
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Toggle(Strings.Terminals.dontShowAgain, isOn: $dontShowAgain)
                    .toggleStyle(.checkbox)

                HStack {
                    Button(Strings.Terminals.cancel) {
                        showCloseTerminalConfirmation = false
                    }
                    .keyboardShortcut(.cancelAction)

                    Button(Strings.Terminals.close) {
                        if dontShowAgain {
                            viewModel.skipCloseConfirmation = true
                            viewModel.scheduleSave()
                        }
                        showCloseTerminalConfirmation = false
                        viewModel.closeFocusedTerminal()
                    }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                }
            }
            .padding(24)
            .frame(width: 340)
        }
        .onChange(of: viewModel.closeTerminalRequested) { _, requested in
            if requested {
                viewModel.closeTerminalRequested = false
                if viewModel.focusedTerminalTitle != nil {
                    if viewModel.skipCloseConfirmation {
                        viewModel.closeFocusedTerminal()
                    } else {
                        showCloseTerminalConfirmation = true
                    }
                }
            }
        }
        .alert(Strings.Environments.newEnvironment, isPresented: $viewModel.showNewEnvironmentAlert) {
            TextField(Strings.Environments.environmentNamePlaceholder, text: $viewModel.newEnvironmentName)
            Button(Strings.Environments.create) {
                let name = viewModel.newEnvironmentName.trimmingCharacters(in: .whitespaces)
                viewModel.addEnvironment(name: name.isEmpty ? nil : name)
            }
            Button(Strings.Terminals.cancel, role: .cancel) {}
        }
        .alert(Strings.Environments.newFolder, isPresented: $viewModel.showNewFolderAlert) {
            TextField(Strings.Environments.folderNamePlaceholder, text: $viewModel.newFolderName)
            Button(Strings.Environments.create) {
                let name = viewModel.newFolderName.trimmingCharacters(in: .whitespaces)
                viewModel.addFolder(name: name.isEmpty ? nil : name)
            }
            Button(Strings.Terminals.cancel, role: .cancel) {}
        }
        .alert(Strings.Accounts.moveBlockedTitle, isPresented: isMoveBlockedAlertPresented) {
            Button(Strings.Accounts.ok, role: .cancel) {}
        } message: {
            Text(viewModel.blockedMoveMessage ?? "")
        }
        .onAppear {
            try? viewModel.installHooks()
        }
    }
}

/// Keeps every environment's board alive so terminals survive switching, and
/// shows only the selected one.
struct EnvironmentBoardsStack: View {
    var environments: [Environment]
    var selectedEnvironmentID: UUID?
    var boardViewModel: (Environment) -> BoardViewModel
    var onRename: (Environment, String) -> Void

    var body: some View {
        ZStack {
            ForEach(environments) { env in
                let isSelected = env.id == selectedEnvironmentID
                BoardView(viewModel: boardViewModel(env), environmentName: env.name, onRename: { newName in
                    onRename(env, newName)
                })
                .opacity(isSelected ? 1 : 0)
                .allowsHitTesting(isSelected)
                // AppKit resolves a drop by hit testing the deepest view under the
                // cursor and walking up its superviews. Hidden boards' web views
                // are still there, so the selected board has to sit on top or the
                // search ends on an invisible terminal and nothing accepts the drop.
                .zIndex(isSelected ? 1 : 0)
            }
        }
    }
}

import SwiftUI

struct AccountsSettingsView: View {
    private enum Constants {
        static let contentPadding: CGFloat = 24
        static let sectionSpacing: CGFloat = 16
        static let rowSpacing: CGFloat = 12
        static let fieldSpacing: CGFloat = 8
    }

    @Bindable var viewModel: AppViewModel
    @State private var newName = ""
    @State private var newDirectory = ""
    @State private var newShowsGroup = true

    private var trimmedName: String {
        newName.trimmingCharacters(in: .whitespaces)
    }

    private var resolvedDirectory: String {
        let typed = newDirectory.trimmingCharacters(in: .whitespaces)
        return typed.isEmpty ? Account.suggestedConfigDirectory(forName: trimmedName) : typed
    }

    private var isDirectoryAvailable: Bool {
        viewModel.isAvailableConfigDirectory(resolvedDirectory)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Constants.sectionSpacing) {
                Text(Strings.Accounts.sectionTitle)
                    .font(.headline)

                Text(Strings.Accounts.description)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: Constants.rowSpacing) {
                    ForEach(viewModel.sortedAccounts) { account in
                        AccountRow(account: account, viewModel: viewModel)
                    }
                }

                Divider()

                addAccountForm

                Text(Strings.Accounts.loginHint)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(Constants.contentPadding)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .task { await viewModel.refreshAuthStatuses() }
    }

    private var addAccountForm: some View {
        VStack(alignment: .leading, spacing: Constants.fieldSpacing) {
            TextField(Strings.Accounts.namePlaceholder, text: $newName)
                .textFieldStyle(.roundedBorder)

            HStack {
                TextField(
                    Strings.Accounts.directoryPlaceholder,
                    text: $newDirectory,
                    prompt: Text(Account.displayPath(Account.suggestedConfigDirectory(forName: trimmedName)))
                )
                .textFieldStyle(.roundedBorder)

                Button(Strings.Accounts.chooseDirectory) {
                    chooseDirectory()
                }
            }

            HStack {
                Toggle(Strings.Accounts.showGroup, isOn: $newShowsGroup)
                    .toggleStyle(.checkbox)

                Spacer()

                Button(Strings.Accounts.addAccount) {
                    addAccount()
                }
                .buttonStyle(.borderedProminent)
                .disabled(trimmedName.isEmpty || !isDirectoryAvailable)
            }

            if !trimmedName.isEmpty && !isDirectoryAvailable {
                Text(Strings.Accounts.directoryUnavailable)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }

    private func addAccount() {
        guard let account = viewModel.addAccount(name: trimmedName, configDirectory: resolvedDirectory, showsGroup: newShowsGroup) else { return }
        Task { await viewModel.refreshAuthStatus(for: account) }
        newName = ""
        newDirectory = ""
        newShowsGroup = true
    }

    private func chooseDirectory() {
        let panel = NSOpenPanel()
        panel.title = Strings.Accounts.chooseDirectoryPanelTitle
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.showsHiddenFiles = true
        panel.directoryURL = URL(fileURLWithPath: ShellUtils.homeDirectory())

        guard panel.runModal() == .OK, let url = panel.url else { return }
        newDirectory = Account.displayPath(url.path)
    }
}

private struct AccountRow: View {
    private enum Constants {
        static let spacing: CGFloat = 12
        static let captionSpacing: CGFloat = 2
        static let statusSpacing: CGFloat = 6
        static let statusDotSize: CGFloat = 7
        static let statusTopPadding: CGFloat = 4
    }

    let account: Account
    let viewModel: AppViewModel

    @FocusState private var isNameFocused: Bool
    @State private var draftName = ""
    @State private var loginTask: Task<Void, Never>?

    private var isLoggingIn: Bool {
        viewModel.accountsLoggingIn.contains(account.id)
    }

    private var loginStatus: some View {
        HStack(spacing: Constants.statusSpacing) {
            if isLoggingIn {
                ProgressView()
                    .controlSize(.small)
            } else {
                Circle()
                    .fill(viewModel.isLoggedIn(account) ? Color.green : Color.gray)
                    .frame(width: Constants.statusDotSize, height: Constants.statusDotSize)
            }

            Text(viewModel.authStatusText(for: account))
                .font(.caption)
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer()

            if isLoggingIn {
                Button(Strings.Accounts.cancelLogin) {
                    loginTask?.cancel()
                }
            } else {
                Button(viewModel.isLoggedIn(account) ? Strings.Accounts.logInAgain : Strings.Accounts.logIn) {
                    loginTask = Task { await viewModel.logIn(to: account) }
                }
            }
        }
        .controlSize(.small)
        .padding(.top, Constants.statusTopPadding)
    }

    private var showsGroup: Binding<Bool> {
        Binding(
            get: { account.showsGroup },
            set: { viewModel.setShowsGroup(account, $0) }
        )
    }

    private var caption: String {
        account.configDirectory.map(Account.displayPath) ?? Strings.Accounts.defaultDirectoryCaption
    }

    var body: some View {
        HStack(alignment: .top, spacing: Constants.spacing) {
            VStack(alignment: .leading, spacing: Constants.captionSpacing) {
                TextField(Strings.Accounts.namePlaceholder, text: $draftName)
                    .textFieldStyle(.roundedBorder)
                    .focused($isNameFocused)
                    .onSubmit { commitName() }
                    .onChange(of: isNameFocused) { _, focused in
                        if !focused { commitName() }
                    }

                Text(caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                loginStatus
            }

            Toggle(Strings.Accounts.showGroup, isOn: showsGroup)
                .toggleStyle(.checkbox)
                .fixedSize()

            Button {
                viewModel.removeAccount(account)
            } label: {
                Image(systemName: Strings.Icons.trash)
            }
            .disabled(!viewModel.canRemoveAccount(account))
            .opacity(account.isDefault ? 0 : 1)
            .help(removeHelp)
        }
        .onAppear { draftName = account.name }
        .onChange(of: account.name) { _, name in draftName = name }
    }

    private var removeHelp: String {
        viewModel.hasRunningClaudeSession(in: account) ? Strings.Accounts.removeBlockedHint : Strings.Accounts.removeAccount
    }

    private func commitName() {
        let trimmed = draftName.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            draftName = account.name
        } else if trimmed != account.name {
            viewModel.renameAccount(account, to: trimmed)
        }
    }
}

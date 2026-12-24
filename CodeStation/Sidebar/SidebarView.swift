import SwiftUI

struct SidebarView: View {
    private enum Constants {
        static let buttonPadding: CGFloat = 8
    }

    @Bindable var viewModel: AppViewModel

    var body: some View {
        List(selection: $viewModel.sidebarSelectedEnvironmentID) {
            SidebarSectionContents(section: .ungrouped, viewModel: viewModel)

            ForEach(viewModel.groupedAccounts) { account in
                SidebarGroupView(account: account, viewModel: viewModel)
            }
        }
        .listStyle(.sidebar)
        // Dropping anywhere on the sidebar background moves an environment out
        // to the top level, so an environment can leave a folder even when no
        // top-level rows exist to drop onto.
        .dropDestination(for: String.self) { items, _ in
            viewModel.handleEnvironmentDrop(items, toFolder: nil)
        }
        .safeAreaInset(edge: .bottom) {
            HStack {
                Menu {
                    Button(Strings.Environments.newEnvironment) {
                        viewModel.newEnvironmentName = ""
                        viewModel.showNewEnvironmentAlert = true
                    }
                    Button(Strings.Environments.newFolder) {
                        viewModel.newFolderName = ""
                        viewModel.showNewFolderAlert = true
                    }
                } label: {
                    Label(Strings.Environments.add, systemImage: Strings.Icons.plus)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .padding(Constants.buttonPadding)

                Spacer()
            }
        }
    }
}

private enum SidebarHeaderStyle {
    static let selectionCornerRadius: CGFloat = 5
    static let selectionOpacity: Double = 0.25
    static let selectionHPadding: CGFloat = 4
    static let selectionVPadding: CGFloat = 2

    static func selectionBackground(isSelected: Bool) -> some View {
        RoundedRectangle(cornerRadius: selectionCornerRadius)
            .fill(Color.accentColor.opacity(isSelected ? selectionOpacity : 0))
    }
}

struct MoveToAccountMenu: View {
    let accounts: [Account]
    let onMove: (Account) -> Void

    var body: some View {
        if !accounts.isEmpty {
            Menu(Strings.Accounts.moveToAccount) {
                ForEach(accounts) { account in
                    Button(account.name) { onMove(account) }
                }
            }
        }
    }
}

/// The folders and top-level environments listed in one sidebar section.
private struct SidebarSectionContents: View {
    let section: SidebarSection
    let viewModel: AppViewModel

    var body: some View {
        ForEach(viewModel.folders(in: section)) { folder in
            SidebarFolderView(folder: folder, viewModel: viewModel)
        }
        .onMove { source, destination in
            viewModel.moveFolder(from: source, to: destination, in: section)
        }

        ForEach(viewModel.topLevelEnvironments(in: section)) { env in
            SidebarRowView(environment: env, viewModel: viewModel)
                .tag(env.id)
                .draggable(env.id.uuidString)
                .dropDestination(for: String.self) { items, _ in
                    viewModel.handleEnvironmentDrop(items, before: env)
                }
        }
        .onMove { source, destination in
            viewModel.moveEnvironment(from: source, to: destination, inFolder: nil, section: section)
        }
    }
}

private struct SidebarGroupView: View {
    private enum Constants {
        static let iconSize: CGFloat = 14
        static let nameFont = Font.system(size: 15, weight: .semibold)
        static let spacing: CGFloat = 6
    }

    let account: Account
    let viewModel: AppViewModel

    @FocusState private var isFieldFocused: Bool
    @State private var isEditing = false
    @State private var editedName = ""

    private var isExpanded: Binding<Bool> {
        Binding(
            get: { account.isExpanded },
            set: { viewModel.setAccountExpanded(account, expanded: $0) }
        )
    }

    private var isSelected: Bool {
        viewModel.sidebarContainerSelection == .account(account.id)
    }

    var body: some View {
        Section(isExpanded: isExpanded) {
            SidebarSectionContents(section: .group(account.id), viewModel: viewModel)
        } header: {
            header
        }
    }

    @ViewBuilder
    private var header: some View {
        HStack(spacing: Constants.spacing) {
            Image(systemName: Strings.Icons.account)
                .font(.system(size: Constants.iconSize))

            if isEditing {
                TextField(Strings.Accounts.namePlaceholder, text: $editedName)
                    .textFieldStyle(.plain)
                    .font(Constants.nameFont)
                    .focused($isFieldFocused)
                    .onSubmit { commitRename() }
                    .onChange(of: isFieldFocused) { _, focused in
                        if !focused { commitRename() }
                    }
            } else {
                Text(account.name)
                    .font(Constants.nameFont)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }

            Spacer()
        }
        .padding(.horizontal, SidebarHeaderStyle.selectionHPadding)
        .padding(.vertical, SidebarHeaderStyle.selectionVPadding)
        .background(SidebarHeaderStyle.selectionBackground(isSelected: isSelected))
        .contentShape(Rectangle())
        .onTapGesture {
            viewModel.toggleContainerSelection(.account(account.id))
        }
        .dropDestination(for: String.self) { items, _ in
            viewModel.handleEnvironmentDrop(items, toAccount: account)
        }
        .contextMenu {
            Button(Strings.Accounts.renameGroup) {
                DispatchQueue.main.async { beginRename() }
            }
        }
    }

    private func beginRename() {
        editedName = account.name
        isEditing = true
        DispatchQueue.main.async { isFieldFocused = true }
    }

    private func commitRename() {
        guard isEditing else { return }
        let trimmed = editedName.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty {
            viewModel.renameAccount(account, to: trimmed)
        }
        isEditing = false
    }
}

private struct SidebarFolderView: View {
    private enum Constants {
        static let iconSize: CGFloat = 12
        static let spacing: CGFloat = 8
    }

    let folder: Folder
    let viewModel: AppViewModel

    @FocusState private var isFieldFocused: Bool
    @State private var isEditing = false
    @State private var editedName = ""

    private var isExpanded: Binding<Bool> {
        Binding(
            get: { folder.isExpanded },
            set: { viewModel.setFolderExpanded(folder, expanded: $0) }
        )
    }

    private var isSelected: Bool {
        viewModel.sidebarContainerSelection == .folder(folder.id)
    }

    var body: some View {
        DisclosureGroup(isExpanded: isExpanded) {
            ForEach(viewModel.environments(in: folder)) { env in
                SidebarRowView(environment: env, viewModel: viewModel)
                    .tag(env.id)
                    .draggable(env.id.uuidString)
                    .dropDestination(for: String.self) { items, _ in
                        viewModel.handleEnvironmentDrop(items, before: env)
                    }
            }
            .onMove { source, destination in
                viewModel.moveEnvironment(from: source, to: destination, inFolder: folder.id)
            }
        } label: {
            label
        }
    }

    @ViewBuilder
    private var label: some View {
        HStack(spacing: Constants.spacing) {
            Image(systemName: Strings.Icons.folder)
                .foregroundStyle(.secondary)
                .font(.system(size: Constants.iconSize))

            if isEditing {
                TextField(Strings.Environments.folderNamePlaceholder, text: $editedName)
                    .textFieldStyle(.plain)
                    .focused($isFieldFocused)
                    .onSubmit { commitRename() }
                    .onChange(of: isFieldFocused) { _, focused in
                        if !focused { commitRename() }
                    }
            } else {
                Text(folder.name)
                    .lineLimit(1)
            }

            Spacer()
        }
        .padding(.horizontal, SidebarHeaderStyle.selectionHPadding)
        .padding(.vertical, SidebarHeaderStyle.selectionVPadding)
        .background(SidebarHeaderStyle.selectionBackground(isSelected: isSelected))
        .contentShape(Rectangle())
        .onTapGesture {
            viewModel.toggleContainerSelection(.folder(folder.id))
        }
        .dropDestination(for: String.self) { items, _ in
            viewModel.handleEnvironmentDrop(items, toFolder: folder.id)
        }
        .contextMenu {
            Button(Strings.Environments.renameFolder) {
                DispatchQueue.main.async { beginRename() }
            }
            MoveToAccountMenu(accounts: viewModel.otherAccounts(than: viewModel.account(for: folder))) { account in
                viewModel.moveFolder(folder, toAccount: account)
            }
            Divider()
            Button(Strings.Environments.deleteFolder, role: .destructive) {
                DispatchQueue.main.async { viewModel.removeFolder(folder) }
            }
        }
    }

    private func beginRename() {
        editedName = folder.name
        isEditing = true
        DispatchQueue.main.async { isFieldFocused = true }
    }

    private func commitRename() {
        guard isEditing else { return }
        let trimmed = editedName.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty {
            viewModel.renameFolder(folder, to: trimmed)
        }
        isEditing = false
    }
}

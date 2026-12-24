import SwiftUI

/// The find bar shown over a terminal while the user searches its text.
struct TerminalSearchBar: View {
    private enum Constants {
        static let spacing: CGFloat = 6
        static let fieldWidth: CGFloat = 160
        static let summaryMinWidth: CGFloat = 64
        static let horizontalPadding: CGFloat = 10
        static let verticalPadding: CGFloat = 6
        static let cornerRadius: CGFloat = 8
        static let borderOpacity: Double = 0.35
        static let shadowOpacity: Double = 0.25
        static let shadowRadius: CGFloat = 6
        static let shadowOffset: CGFloat = 2
    }

    let viewModel: TerminalSessionViewModel
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        HStack(spacing: Constants.spacing) {
            Image(systemName: Strings.Icons.magnifyingGlass)
                .foregroundStyle(.secondary)

            TextField(Strings.Search.placeholder, text: query)
                .textFieldStyle(.plain)
                .frame(width: Constants.fieldWidth)
                .focused($isFieldFocused)
                .onKeyPress(.return, phases: .down) { press in
                    press.modifiers.contains(.shift) ? viewModel.findPrevious() : viewModel.findNext()
                    return .handled
                }
                .onExitCommand { viewModel.endSearch() }

            Text(viewModel.searchSummary)
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(minWidth: Constants.summaryMinWidth, alignment: .trailing)

            Button { viewModel.findPrevious() } label: {
                Image(systemName: Strings.Icons.chevronUp)
            }
            .help(Strings.Search.previous)
            .accessibilityLabel(Strings.Search.previous)
            .disabled(viewModel.searchQuery.isEmpty)

            Button { viewModel.findNext() } label: {
                Image(systemName: Strings.Icons.chevronDown)
            }
            .help(Strings.Search.next)
            .accessibilityLabel(Strings.Search.next)
            .disabled(viewModel.searchQuery.isEmpty)

            Button { viewModel.endSearch() } label: {
                Image(systemName: Strings.Icons.xmark)
            }
            .help(Strings.Search.close)
            .accessibilityLabel(Strings.Search.close)
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, Constants.horizontalPadding)
        .padding(.vertical, Constants.verticalPadding)
        .background {
            RoundedRectangle(cornerRadius: Constants.cornerRadius).fill(.regularMaterial)
        }
        .overlay {
            RoundedRectangle(cornerRadius: Constants.cornerRadius)
                .strokeBorder(Color.gray.opacity(Constants.borderOpacity))
        }
        .shadow(color: .black.opacity(Constants.shadowOpacity), radius: Constants.shadowRadius, y: Constants.shadowOffset)
        .onAppear { isFieldFocused = true }
        .onChange(of: viewModel.searchFocusRequest) { isFieldFocused = true }
    }

    private var query: Binding<String> {
        Binding(
            get: { viewModel.searchQuery },
            set: { viewModel.updateSearchQuery($0) }
        )
    }
}

import Foundation

@Observable
class Account: Identifiable {
    let id: UUID
    var name: String
    // nil is the default login. Claude Code keys its stored login to the value
    // of CLAUDE_CONFIG_DIR, so pointing it at ~/.claude explicitly reads as
    // logged out; the default login only works with the variable left alone.
    var configDirectory: String?
    var showsGroup: Bool
    var sortOrder: Int
    var isExpanded: Bool

    var isDefault: Bool { configDirectory == nil }

    init(
        id: UUID = UUID(),
        name: String,
        configDirectory: String? = nil,
        showsGroup: Bool = false,
        sortOrder: Int = 0,
        isExpanded: Bool = true
    ) {
        self.id = id
        self.name = name
        self.configDirectory = configDirectory
        self.showsGroup = showsGroup
        self.sortOrder = sortOrder
        self.isExpanded = isExpanded
    }

    static func normalizedConfigDirectory(_ path: String) -> String {
        let trimmed = path.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return "" }
        return ((trimmed as NSString).expandingTildeInPath as NSString).standardizingPath
    }

    static func displayPath(_ path: String) -> String {
        (path as NSString).abbreviatingWithTildeInPath
    }

    static func suggestedConfigDirectory(forName name: String) -> String {
        let slug = name.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "-")
        let suffix = slug.isEmpty ? Strings.Accounts.fallbackDirectorySuffix : slug
        return normalizedConfigDirectory("~/\(Strings.Accounts.directoryPrefix)\(suffix)")
    }
}

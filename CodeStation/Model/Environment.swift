import Foundation

@Observable
class Environment: Identifiable {
    let id: UUID
    var name: String
    var sortOrder: Int
    var folderID: UUID?
    var isStarred: Bool
    // Only read for top-level environments; inside a folder the folder's account wins.
    var accountID: UUID?

    init(id: UUID = UUID(), name: String, sortOrder: Int, folderID: UUID? = nil, isStarred: Bool = false, accountID: UUID? = nil) {
        self.id = id
        self.name = name
        self.sortOrder = sortOrder
        self.folderID = folderID
        self.isStarred = isStarred
        self.accountID = accountID
    }
}

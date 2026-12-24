import Foundation

struct StoreSnapshot: Codable {
    var environments: [EnvironmentSnapshot]
    var selectedEnvironmentID: UUID?
    var fontSize: Double
    var notificationSettings: NotificationSettings?
    var promptButtons: [PromptButton]?
    var skipCloseConfirmation: Bool?
    var folders: [FolderSnapshot]?
    var starColor: String?
    var accounts: [AccountSnapshot]?
    var themeID: String?
    var barStyle: String?
    var glassOpacity: Double?
    var terminalBackground: String?
    var terminalCustomBackground: String?
    var terminalTextColor: String?
    var terminalFontFamily: String?
    var recentTerminalColors: [String]?
}

struct AccountSnapshot: Codable {
    var id: UUID
    var name: String
    var configDirectory: String?
    var showsGroup: Bool
    var sortOrder: Int
    var isExpanded: Bool
}

struct FolderSnapshot: Codable {
    var id: UUID
    var name: String
    var sortOrder: Int
    var isExpanded: Bool
    var accountID: UUID? = nil
}

struct EnvironmentSnapshot: Codable {
    var id: UUID
    var name: String
    var sortOrder: Int
    var sessions: [SessionSnapshot]
    var columnProportions: [Double]
    var rowProportion: Double
    var folderID: UUID? = nil
    var isStarred: Bool? = nil
    var accountID: UUID? = nil
}

struct SessionSnapshot: Codable {
    var gridIndex: Int
    var title: String
    var userEditedTitle: Bool
    var sessionDescription: String
    var currentDirectory: String?
}

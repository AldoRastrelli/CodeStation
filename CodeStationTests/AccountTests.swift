import XCTest
@testable import CodeStation

final class AccountTests: XCTestCase {

    // MARK: - Init

    func testDefaultInit() {
        let account = Account(name: "Default")
        XCTAssertEqual(account.name, "Default")
        XCTAssertNil(account.configDirectory)
        XCTAssertFalse(account.showsGroup)
        XCTAssertEqual(account.sortOrder, 0)
        XCTAssertTrue(account.isExpanded)
    }

    func testAccountWithoutConfigDirectoryIsDefault() {
        XCTAssertTrue(Account(name: "Default").isDefault)
    }

    func testAccountWithConfigDirectoryIsNotDefault() {
        XCTAssertFalse(Account(name: "Personal", configDirectory: "/tmp/claude-personal").isDefault)
    }

    func testUniqueIDs() {
        XCTAssertNotEqual(Account(name: "A").id, Account(name: "B").id)
    }

    // MARK: - Config directory

    func testNormalizedConfigDirectoryExpandsTilde() {
        XCTAssertEqual(Account.normalizedConfigDirectory("~/.claude-personal"), NSHomeDirectory() + "/.claude-personal")
    }

    func testNormalizedConfigDirectoryDropsTrailingSlashAndWhitespace() {
        XCTAssertEqual(Account.normalizedConfigDirectory("  /tmp/claude-personal/ "), "/tmp/claude-personal")
    }

    func testNormalizedConfigDirectoryOfEmptyInputIsEmpty() {
        XCTAssertEqual(Account.normalizedConfigDirectory("   "), "")
    }

    func testSuggestedConfigDirectoryUsesTheNameAsSlug() {
        XCTAssertEqual(Account.suggestedConfigDirectory(forName: "Personal"), NSHomeDirectory() + "/.claude-personal")
        XCTAssertEqual(Account.suggestedConfigDirectory(forName: "My Work!"), NSHomeDirectory() + "/.claude-my-work")
    }

    func testSuggestedConfigDirectoryFallsBackWithoutUsableName() {
        XCTAssertEqual(Account.suggestedConfigDirectory(forName: " !! "), NSHomeDirectory() + "/.claude-account")
    }

    func testDisplayPathAbbreviatesHome() {
        XCTAssertEqual(Account.displayPath(NSHomeDirectory() + "/.claude-personal"), "~/.claude-personal")
    }

    // MARK: - Persistence

    func testAccountSnapshotRoundTrip() throws {
        let snapshot = AccountSnapshot(id: UUID(), name: "Personal", configDirectory: "/tmp/p", showsGroup: true, sortOrder: 2, isExpanded: false)
        let decoded = try JSONDecoder().decode(AccountSnapshot.self, from: JSONEncoder().encode(snapshot))
        XCTAssertEqual(decoded.id, snapshot.id)
        XCTAssertEqual(decoded.name, "Personal")
        XCTAssertEqual(decoded.configDirectory, "/tmp/p")
        XCTAssertTrue(decoded.showsGroup)
        XCTAssertEqual(decoded.sortOrder, 2)
        XCTAssertFalse(decoded.isExpanded)
    }

    func testStoreSavedBeforeAccountsDecodesWithoutThem() throws {
        let envID = UUID()
        let folderID = UUID()
        let json = """
        {
          "environments": [{"id": "\(envID.uuidString)", "name": "Env", "sortOrder": 0, "sessions": [], "columnProportions": [], "rowProportion": 0.5}],
          "folders": [{"id": "\(folderID.uuidString)", "name": "Work", "sortOrder": 0, "isExpanded": true}],
          "fontSize": 13
        }
        """
        let snapshot = try JSONDecoder().decode(StoreSnapshot.self, from: Data(json.utf8))
        XCTAssertNil(snapshot.accounts)
        XCTAssertNil(snapshot.environments[0].accountID)
        XCTAssertNil(snapshot.folders?[0].accountID)
    }
}

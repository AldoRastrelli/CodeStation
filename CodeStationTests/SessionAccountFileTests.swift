import XCTest
@testable import CodeStation

final class SessionAccountFileTests: XCTestCase {

    private var directory: URL!

    override func setUp() {
        super.setUp()
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("codestation-account-tests-\(UUID().uuidString)")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: directory)
        super.tearDown()
    }

    func testURLIsNamedAfterTheSession() {
        let sessionID = UUID()
        let url = SessionAccountFile.url(for: sessionID, in: directory)
        XCTAssertEqual(url.lastPathComponent, sessionID.uuidString)
        XCTAssertEqual(url.deletingLastPathComponent().path, directory.path)
    }

    func testWriteStoresTheConfigDirectoryAndCreatesTheFolder() throws {
        let url = SessionAccountFile.url(for: UUID(), in: directory)
        SessionAccountFile.write(configDirectory: "/tmp/claude personal", to: url)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "/tmp/claude personal")
    }

    func testWriteForTheDefaultLoginLeavesAnEmptyFile() throws {
        let url = SessionAccountFile.url(for: UUID(), in: directory)
        SessionAccountFile.write(configDirectory: "/tmp/p", to: url)
        SessionAccountFile.write(configDirectory: nil, to: url)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "")
    }

    func testRemoveDeletesTheFile() {
        let url = SessionAccountFile.url(for: UUID(), in: directory)
        SessionAccountFile.write(configDirectory: "/tmp/p", to: url)
        SessionAccountFile.remove(at: url)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    func testRemoveOfMissingFileDoesNotCrash() {
        SessionAccountFile.remove(at: SessionAccountFile.url(for: UUID(), in: directory))
    }
}

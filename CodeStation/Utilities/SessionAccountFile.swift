import Foundation

/// One file per terminal holding the Claude config folder of its account.
/// The shell rereads it before every command, so an environment that moves to
/// another account takes effect on the next `claude` without a restart.
enum SessionAccountFile {
    static let defaultDirectory = FileManager.default.temporaryDirectory
        .appendingPathComponent(Strings.Shell.accountTmpDir)

    static func url(for sessionID: UUID, in directory: URL = defaultDirectory) -> URL {
        directory.appendingPathComponent(sessionID.uuidString)
    }

    /// An empty file means the default login.
    static func write(configDirectory: String?, to url: URL) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? (configDirectory ?? "").write(to: url, atomically: true, encoding: .utf8)
    }

    static func remove(at url: URL) {
        try? FileManager.default.removeItem(at: url)
    }
}

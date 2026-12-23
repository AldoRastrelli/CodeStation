import Foundation

enum PersistenceService {
    static let saveURL: URL = {
        let dir = storeDirectory(environment: ProcessInfo.processInfo.environment)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(Strings.Persistence.filename)
    }()

    // A test run launches the app and builds view models that save on a timer
    // and on quit. Pointed at the real store, they overwrite the developer's
    // own environments, so a test run gets a store of its own.
    static func storeDirectory(environment: [String: String]) -> URL {
        if environment[Strings.Persistence.testRunEnvVar] != nil {
            return FileManager.default.temporaryDirectory
                .appendingPathComponent("\(Strings.Persistence.testStoreDirPrefix)\(ProcessInfo.processInfo.processIdentifier)")
        }
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent(Strings.Persistence.appSupportDir)
    }

    static func save(snapshot: StoreSnapshot) {
        do {
            let data = try JSONEncoder().encode(snapshot)
            try data.write(to: saveURL, options: .atomic)
        } catch {
            print("\(Strings.Persistence.saveFailed) \(error)")
        }
    }

    static func load() -> StoreSnapshot? {
        guard FileManager.default.fileExists(atPath: saveURL.path) else { return nil }
        do {
            let data = try Data(contentsOf: saveURL)
            return try JSONDecoder().decode(StoreSnapshot.self, from: data)
        } catch {
            print("\(Strings.Persistence.loadFailed) \(error)")
            return nil
        }
    }

    // Writes a snapshot to an arbitrary location as human-readable JSON so the
    // user can keep a portable backup of their configuration.
    static func exportSnapshot(_ snapshot: StoreSnapshot, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(snapshot)
        try data.write(to: url, options: .atomic)
    }

    static func importSnapshot(from url: URL) throws -> StoreSnapshot {
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(StoreSnapshot.self, from: data)
    }
}

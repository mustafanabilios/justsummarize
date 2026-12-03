import CoreLogic
import Foundation

/// The whole library as one compressed file in the app's iCloud Drive container.
/// Plain iCloud Drive, not CloudKit: iCloud itself moves the file between the person's devices.
enum ICloudLibraryFile {
    static let fileName = "JustSummarize Library.jslib"

    enum Failure: Error {
        case unreadable, newerVersion
    }

    struct Loaded: Sendable {
        var snapshot: SyncSnapshot?
        /// Two devices wrote at once. The versions were merged and must be written back to settle it.
        var hadConflicts: Bool
    }

    /// The file's location, or nil when iCloud Drive is off or the container isn't set up.
    static func locate() async -> URL? {
        await Task.detached(priority: .utility) { () -> URL? in
            let manager = FileManager.default
            guard manager.ubiquityIdentityToken != nil,
                  let root = manager.url(forUbiquityContainerIdentifier: AppConfig.iCloudContainer) else { return nil }
            let folder = root.appendingPathComponent("Documents", isDirectory: true)
            try? manager.createDirectory(at: folder, withIntermediateDirectories: true)
            return folder.appendingPathComponent(fileName)
        }.value
    }

    static func read(_ url: URL) async throws -> Loaded {
        try await Task.detached(priority: .utility) { try readNow(url) }.value
    }

    static func write(_ snapshot: SyncSnapshot, to url: URL) async throws {
        let data = try encode(snapshot)
        try await Task.detached(priority: .utility) { try writeNow(data, to: url) }.value
    }

    static func delete(_ url: URL) async -> Bool {
        await Task.detached(priority: .utility) { () -> Bool in
            guard FileManager.default.fileExists(atPath: url.path) else { return true }
            var coordination: NSError?
            var removed = false
            NSFileCoordinator(filePresenter: nil).coordinate(writingItemAt: url, options: .forDeleting, error: &coordination) { target in
                removed = (try? FileManager.default.removeItem(at: target)) != nil
            }
            return removed && coordination == nil
        }.value
    }

    // MARK: Coding

    static func encode(_ snapshot: SyncSnapshot) throws -> Data {
        let json = try SyncCodec.encoder().encode(snapshot)
        return try (json as NSData).compressed(using: .lzfse) as Data
    }

    static func decode(_ data: Data) throws -> SyncSnapshot {
        let json = (try? (data as NSData).decompressed(using: .lzfse) as Data) ?? data
        let snapshot = try SyncCodec.decoder().decode(SyncSnapshot.self, from: json)
        // A file from a newer app must not be overwritten by this one.
        guard snapshot.version <= SyncSnapshot.currentVersion else { throw Failure.newerVersion }
        return snapshot
    }

    // MARK: File access (coordinated, so iCloud and this app never touch it at the same moment)

    private static func readNow(_ url: URL) throws -> Loaded {
        let manager = FileManager.default
        guard manager.fileExists(atPath: url.path) else { return Loaded(snapshot: nil, hadConflicts: false) }
        try? manager.startDownloadingUbiquitousItem(at: url)

        var coordination: NSError?
        var blobs: [Data] = []
        var conflicts = false
        var failure: Error?
        NSFileCoordinator(filePresenter: nil).coordinate(readingItemAt: url, options: [], error: &coordination) { readable in
            do {
                blobs.append(try Data(contentsOf: readable))
                for version in NSFileVersion.unresolvedConflictVersionsOfItem(at: readable) ?? [] {
                    conflicts = true
                    if let other = try? Data(contentsOf: version.url) { blobs.append(other) }
                }
            } catch {
                failure = error
            }
        }
        if let coordination { throw coordination }
        if let failure { throw failure }

        var merged: SyncSnapshot?
        for blob in blobs {
            let snapshot = try decode(blob)
            merged = merged.map { SyncEngine.merge($0, snapshot) } ?? snapshot
        }
        return Loaded(snapshot: merged, hadConflicts: conflicts)
    }

    private static func writeNow(_ data: Data, to url: URL) throws {
        var coordination: NSError?
        var failure: Error?
        NSFileCoordinator(filePresenter: nil).coordinate(writingItemAt: url, options: .forReplacing, error: &coordination) { writable in
            do {
                try data.write(to: writable, options: .atomic)
                for version in NSFileVersion.unresolvedConflictVersionsOfItem(at: writable) ?? [] { version.isResolved = true }
                try? NSFileVersion.removeOtherVersionsOfItem(at: writable)
            } catch {
                failure = error
            }
        }
        if let coordination { throw coordination }
        if let failure { throw failure }
    }
}

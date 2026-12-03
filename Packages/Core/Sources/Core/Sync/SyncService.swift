import CoreLogic
import Foundation
import Observation
import SwiftData

/// Keeps the library the same on every device of a signed-in person, through one file in iCloud Drive.
@MainActor
@Observable
public final class SyncService {
    public static let shared = SyncService()

    public enum Status: Sendable, Equatable {
        case off, idle, syncing, unavailable, failed
    }

    private static let enabledKey = "sync.enabled"
    private static let lastSyncKey = "sync.last"

    public private(set) var status: Status = .off
    public private(set) var lastSync: Date?
    /// Called after other devices' changes were written into the library.
    @ObservationIgnored public var onLibraryChanged: (() -> Void)?

    public var isEnabled: Bool {
        didSet {
            SharedContainer.defaults.set(isEnabled, forKey: Self.enabledKey)
            if isEnabled { request() } else { status = .off }
        }
    }

    @ObservationIgnored private let account = AccountService.shared
    @ObservationIgnored private var isRunning = false
    @ObservationIgnored private var runAgain = false

    private init() {
        isEnabled = SharedContainer.defaults.object(forKey: Self.enabledKey) as? Bool ?? true
        if let stamp = SharedContainer.defaults.object(forKey: Self.lastSyncKey) as? Double {
            lastSync = Date(timeIntervalSince1970: stamp)
        }
    }

    /// Syncs soon. Calls that arrive during a sync are folded into one more round.
    public func request() {
        Task { await sync() }
    }

    public func sync() async {
        guard account.isSignedIn, isEnabled else { status = .off; return }
        if isRunning { runAgain = true; return }
        isRunning = true
        status = .syncing
        repeat {
            runAgain = false
            await runOnce()
        } while runAgain && status != .unavailable && status != .failed
        isRunning = false
    }

    /// Removes the synced copy from iCloud Drive. The library on this iPhone stays.
    public func deleteCloudCopy() async -> Bool {
        guard let url = await ICloudLibraryFile.locate() else { return false }
        let removed = await ICloudLibraryFile.delete(url)
        if removed { resetState() }
        return removed
    }

    /// Forgets what was synced, e.g. when signing out.
    public func resetState() {
        try? FileManager.default.removeItem(at: Self.stateURL)
        SharedContainer.defaults.removeObject(forKey: Self.lastSyncKey)
        lastSync = nil
        status = .off
    }

    // MARK: One round

    private func runOnce() async {
        guard let url = await ICloudLibraryFile.locate() else { status = .unavailable; return }
        let context = Persistence.shared.mainContext
        let local = SyncMapper.summaries(in: context)
        let profile = account.profile
        let state = Self.loadState()

        let loaded: ICloudLibraryFile.Loaded
        do { loaded = try await ICloudLibraryFile.read(url) } catch { status = .failed; return }

        let outcome = await Task.detached(priority: .utility) {
            SyncEngine.reconcile(local: local, localProfile: profile, state: state, remote: loaded.snapshot, now: Date())
        }.value

        if !outcome.upserts.isEmpty || !outcome.deletes.isEmpty {
            SyncMapper.apply(upserts: outcome.upserts, deletes: outcome.deletes, in: context)
            onLibraryChanged?()
        }
        if let incoming = outcome.profileToApply { account.apply(incoming) }

        if outcome.needsUpload || loaded.hadConflicts {
            do { try await ICloudLibraryFile.write(outcome.merged, to: url) } catch { status = .failed; return }
        }
        // What was written into the library is recorded as it now reads back, so a round trip never looks like an edit.
        var newState = outcome.newState
        if !outcome.upserts.isEmpty {
            let written = Set(outcome.upserts.map(\.id))
            let readBack = SyncMapper.summaries(in: context).filter { written.contains($0.id) }
            let hashes = await Task.detached(priority: .utility) { readBack.map { ($0.id.uuidString, SyncCodec.hash($0)) } }.value
            for (key, hash) in hashes {
                if let entry = newState.known[key] { newState.known[key] = SyncState.Entry(hash: hash, updatedAt: entry.updatedAt) }
            }
        }
        Self.saveState(newState)
        let now = Date()
        lastSync = now
        SharedContainer.defaults.set(now.timeIntervalSince1970, forKey: Self.lastSyncKey)
        status = .idle
    }

    // MARK: State on disk

    private static var stateURL: URL {
        URL.applicationSupportDirectory.appendingPathComponent("SyncState.json")
    }

    private static func loadState() -> SyncState {
        guard let data = try? Data(contentsOf: stateURL),
              let state = try? SyncCodec.decoder().decode(SyncState.self, from: data) else { return SyncState() }
        return state
    }

    private static func saveState(_ state: SyncState) {
        guard let data = try? SyncCodec.encoder().encode(state) else { return }
        try? FileManager.default.createDirectory(at: stateURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: stateURL, options: .atomic)
    }
}

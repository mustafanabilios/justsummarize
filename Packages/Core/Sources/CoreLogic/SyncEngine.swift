import Foundation

public struct SyncOutcome: Sendable, Equatable {
    /// What every device should now hold.
    public var merged: SyncSnapshot
    /// Summaries to write into this device's library.
    public var upserts: [SyncSummary]
    /// Summaries to remove from this device's library.
    public var deletes: [UUID]
    public var profileToApply: SyncProfile?
    /// Whether the file in iCloud differs from `merged`.
    public var needsUpload: Bool
    public var newState: SyncState
}

public enum SyncEngine {
    /// Deletions are remembered this long, so a device that was offline for a while still hears about them.
    public static let tombstoneLifetime: TimeInterval = 90 * 24 * 3600

    /// Merges two snapshots: the newest change to each summary wins. A record beats a deletion made at the same instant.
    public static func merge(_ a: SyncSnapshot, _ b: SyncSnapshot) -> SyncSnapshot {
        var records: [UUID: SyncRecord] = [:]
        for record in a.records + b.records {
            if let existing = records[record.summary.id], existing.updatedAt >= record.updatedAt { continue }
            records[record.summary.id] = record
        }
        var deleted: [UUID: SyncTombstone] = [:]
        for tombstone in a.deleted + b.deleted {
            if let existing = deleted[tombstone.id], existing.deletedAt >= tombstone.deletedAt { continue }
            deleted[tombstone.id] = tombstone
        }
        for (id, tombstone) in deleted {
            if let record = records[id] {
                if tombstone.deletedAt > record.updatedAt { records[id] = nil } else { deleted[id] = nil }
            }
        }
        let profile = [a.profile, b.profile].compactMap { $0 }.max { $0.updatedAt < $1.updatedAt }
        return SyncSnapshot(version: max(a.version, b.version),
                            records: records.values.sorted { ($0.summary.createdAt, $0.summary.id.uuidString) < ($1.summary.createdAt, $1.summary.id.uuidString) },
                            deleted: deleted.values.sorted { ($0.deletedAt, $0.id.uuidString) < ($1.deletedAt, $1.id.uuidString) },
                            profile: profile)
    }

    public static func reconcile(local: [SyncSummary], localProfile: SyncProfile?, state: SyncState,
                                 remote: SyncSnapshot?, now: Date) -> SyncOutcome {
        let now = SyncCodec.stamp(now)
        let remoteRecords = Dictionary((remote?.records ?? []).map { ($0.summary.id.uuidString, $0) }, uniquingKeysWith: { $1 })

        // This device's view: its own edits are stamped now, untouched summaries keep their old stamp.
        var records: [SyncRecord] = []
        var localIDs = Set<String>()
        for summary in local {
            let key = summary.id.uuidString
            localIDs.insert(key)
            let fingerprint = SyncCodec.hash(summary)
            let updatedAt: Date
            if let known = state.known[key] {
                updatedAt = known.hash == fingerprint ? known.updatedAt : now
            } else if let remoteRecord = remoteRecords[key] {
                // No history for it here (a reinstall, say): the copy in iCloud is the reference.
                updatedAt = SyncCodec.hash(remoteRecord.summary) == fingerprint ? remoteRecord.updatedAt : remoteRecord.updatedAt.addingTimeInterval(-0.001)
            } else {
                updatedAt = now
            }
            records.append(SyncRecord(updatedAt: updatedAt, summary: summary))
        }
        var tombstones: [SyncTombstone] = []
        var deletedState = state.deleted
        for key in state.known.keys where !localIDs.contains(key) {
            if let id = UUID(uuidString: key) {
                let when = deletedState[key] ?? now
                deletedState[key] = when
                tombstones.append(SyncTombstone(id: id, deletedAt: when))
            }
        }
        for (key, when) in deletedState where !localIDs.contains(key) {
            if let id = UUID(uuidString: key), !tombstones.contains(where: { $0.id == id }) {
                tombstones.append(SyncTombstone(id: id, deletedAt: when))
            }
        }
        var profile = localProfile
        if let localProfile, state.profileUpdatedAt != localProfile.updatedAt {
            profile = SyncProfile(name: localProfile.name, avatarJPEG: localProfile.avatarJPEG, updatedAt: localProfile.updatedAt)
        }
        let mine = SyncSnapshot(records: records, deleted: tombstones, profile: profile)
        var merged = merge(mine, remote ?? SyncSnapshot())
        merged.deleted.removeAll { now.timeIntervalSince($0.deletedAt) > tombstoneLifetime }

        let localByID = Dictionary(local.map { ($0.id.uuidString, $0) }, uniquingKeysWith: { $1 })
        var upserts: [SyncSummary] = []
        for record in merged.records where localByID[record.summary.id.uuidString] != record.summary {
            upserts.append(record.summary)
        }
        let deletes = merged.deleted.map(\.id).filter { localByID[$0.uuidString] != nil }

        var known: [String: SyncState.Entry] = [:]
        for record in merged.records {
            known[record.summary.id.uuidString] = SyncState.Entry(hash: SyncCodec.hash(record.summary), updatedAt: record.updatedAt)
        }
        var newDeleted: [String: Date] = [:]
        for tombstone in merged.deleted { newDeleted[tombstone.id.uuidString] = tombstone.deletedAt }
        // Known entries stay known until the deletion has been recorded in the merged snapshot.
        let newState = SyncState(known: known, deleted: newDeleted, profileUpdatedAt: merged.profile?.updatedAt)

        let profileToApply = (merged.profile != nil && merged.profile != localProfile && merged.profile?.updatedAt != localProfile?.updatedAt)
            ? merged.profile : nil
        return SyncOutcome(merged: merged, upserts: upserts, deletes: deletes, profileToApply: profileToApply,
                           needsUpload: merged != remote, newState: newState)
    }
}

import Foundation
import Testing
@testable import CoreLogic

struct SyncTests {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    private func summary(_ id: Int, title: String = "A", favorite: Bool = false) -> SyncSummary {
        SyncSummary(id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", id))!,
                    createdAt: t0, title: title, kind: "text", sourceURL: nil, mode: "keyPoints", length: "medium",
                    language: "en", engine: "cloud", goldenLine: "g", worthScore: 5, worthReason: "r", summary: "s",
                    keyPoints: ["k"], keyTerms: [], isFavorite: favorite, tags: [], sourceText: "text", pageCount: nil,
                    durationSeconds: nil, flashcards: [], messages: [])
    }

    private func time(_ seconds: Double) -> Date { t0.addingTimeInterval(seconds) }

    @Test func firstSyncUploadsEverything() {
        let out = SyncEngine.reconcile(local: [summary(1), summary(2)], localProfile: nil, state: SyncState(), remote: nil, now: time(10))
        #expect(out.merged.records.count == 2)
        #expect(out.needsUpload)
        #expect(out.upserts.isEmpty && out.deletes.isEmpty)
    }

    @Test func aNewDevicePullsTheLibrary() {
        let first = SyncEngine.reconcile(local: [summary(1), summary(2)], localProfile: nil, state: SyncState(), remote: nil, now: time(10))
        let second = SyncEngine.reconcile(local: [], localProfile: nil, state: SyncState(), remote: first.merged, now: time(20))
        #expect(second.upserts.count == 2)
        #expect(!second.needsUpload)
    }

    @Test func syncingTwiceChangesNothing() {
        let first = SyncEngine.reconcile(local: [summary(1)], localProfile: nil, state: SyncState(), remote: nil, now: time(10))
        let again = SyncEngine.reconcile(local: [summary(1)], localProfile: nil, state: first.newState, remote: first.merged, now: time(20))
        #expect(again.upserts.isEmpty && again.deletes.isEmpty && !again.needsUpload)
    }

    @Test func theNewestEditWins() {
        let base = SyncEngine.reconcile(local: [summary(1)], localProfile: nil, state: SyncState(), remote: nil, now: time(10))
        // Device B edits later and uploads.
        let editedOnB = SyncEngine.reconcile(local: [summary(1, favorite: true)], localProfile: nil, state: base.newState, remote: base.merged, now: time(50))
        #expect(editedOnB.needsUpload)
        // Device A, which still has the old copy, receives it.
        let onA = SyncEngine.reconcile(local: [summary(1)], localProfile: nil, state: base.newState, remote: editedOnB.merged, now: time(60))
        #expect(onA.upserts.first?.isFavorite == true)
        #expect(!onA.needsUpload)
    }

    @Test func aLocalEditBeatsOlderRemote() {
        let base = SyncEngine.reconcile(local: [summary(1)], localProfile: nil, state: SyncState(), remote: nil, now: time(10))
        let edited = SyncEngine.reconcile(local: [summary(1, title: "New")], localProfile: nil, state: base.newState, remote: base.merged, now: time(40))
        #expect(edited.merged.records.first?.summary.title == "New")
        #expect(edited.upserts.isEmpty)
        #expect(edited.needsUpload)
    }

    @Test func aDeletionReachesOtherDevices() {
        let base = SyncEngine.reconcile(local: [summary(1), summary(2)], localProfile: nil, state: SyncState(), remote: nil, now: time(10))
        let deleted = SyncEngine.reconcile(local: [summary(2)], localProfile: nil, state: base.newState, remote: base.merged, now: time(30))
        #expect(deleted.merged.records.count == 1)
        #expect(deleted.merged.deleted.count == 1)
        let other = SyncEngine.reconcile(local: [summary(1), summary(2)], localProfile: nil, state: base.newState, remote: deleted.merged, now: time(40))
        #expect(other.deletes == [summary(1).id])
    }

    @Test func aLaterEditBringsBackADeletedSummary() {
        let base = SyncEngine.reconcile(local: [summary(1)], localProfile: nil, state: SyncState(), remote: nil, now: time(10))
        let deleted = SyncEngine.reconcile(local: [], localProfile: nil, state: base.newState, remote: base.merged, now: time(30))
        // Another device edited it after the deletion.
        let edited = SyncEngine.reconcile(local: [summary(1, favorite: true)], localProfile: nil, state: base.newState, remote: base.merged, now: time(60))
        let merged = SyncEngine.merge(deleted.merged, edited.merged)
        #expect(merged.records.count == 1)
        #expect(merged.deleted.isEmpty)
    }

    @Test func oldDeletionsAreForgotten() {
        let base = SyncEngine.reconcile(local: [summary(1)], localProfile: nil, state: SyncState(), remote: nil, now: time(10))
        let deleted = SyncEngine.reconcile(local: [], localProfile: nil, state: base.newState, remote: base.merged, now: time(30))
        let later = SyncEngine.reconcile(local: [], localProfile: nil, state: deleted.newState, remote: deleted.merged,
                                         now: time(30 + SyncEngine.tombstoneLifetime + 100))
        #expect(later.merged.deleted.isEmpty)
    }

    @Test func theNewerProfileWins() {
        let old = SyncProfile(name: "A", avatarJPEG: nil, updatedAt: time(5))
        let new = SyncProfile(name: "B", avatarJPEG: Data([1, 2]), updatedAt: time(9))
        let remote = SyncSnapshot(profile: new)
        let out = SyncEngine.reconcile(local: [], localProfile: old, state: SyncState(profileUpdatedAt: old.updatedAt), remote: remote, now: time(20))
        #expect(out.profileToApply == new)
    }

    @Test func snapshotsSurviveJSON() throws {
        let snapshot = SyncSnapshot(records: [SyncRecord(updatedAt: time(1.234), summary: summary(1))],
                                    deleted: [SyncTombstone(id: summary(2).id, deletedAt: time(2))])
        let data = try SyncCodec.encoder().encode(snapshot)
        #expect(try SyncCodec.decoder().decode(SyncSnapshot.self, from: data) == snapshot)
    }
}

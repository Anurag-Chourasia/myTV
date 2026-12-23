import Foundation

protocol CloudSyncableFavoriteStoring: FavoriteChannelStoring {
    func syncFromCloud() async -> Set<String>
}

final class CloudSyncedFavoriteChannelStore: CloudSyncableFavoriteStoring, @unchecked Sendable {
    private actor SyncCoordinator {
        private var uploadTask: Task<Void, Never>?
        private var hasPendingLocalChanges = false
        private var highestSeenRevision = 0
        private var lastSyncedBaseline: Set<String>?

        func recordLocalRevision(_ revision: Int) -> Bool {
            guard revision > highestSeenRevision else { return false }
            highestSeenRevision = revision
            hasPendingLocalChanges = true
            return true
        }

        func enqueuePush(
            revision: Int,
            ids: Set<String>,
            ownerID: UUID,
            cloudSync: any FavoriteCloudSyncing
        ) {
            guard recordLocalRevision(revision) else { return }
            let previous = uploadTask
            uploadTask = Task {
                await previous?.value
                guard self.highestSeenRevision == revision else { return }
                let pushed = await cloudSync.push(ids, ownerID: ownerID)
                if pushed, self.highestSeenRevision == revision {
                    self.hasPendingLocalChanges = false
                    self.lastSyncedBaseline = ids
                }
            }
        }

        func reconcile(
            local: any FavoriteChannelStoring,
            ownerID: UUID,
            cloudSync: any FavoriteCloudSyncing,
            currentRevision: @Sendable () -> Int
        ) async -> Set<String> {
            await uploadTask?.value
            let startRevision = max(highestSeenRevision, currentRevision())
            let localBeforePull = local.load()

            if hasPendingLocalChanges {
                let pushed = await cloudSync.push(localBeforePull, ownerID: ownerID)
                if pushed, currentRevision() == startRevision {
                    hasPendingLocalChanges = false
                    lastSyncedBaseline = localBeforePull
                }
                return local.load()
            }

            guard let remoteIDs = await cloudSync.pull(ownerID: ownerID) else {
                return local.load()
            }
            guard currentRevision() == startRevision else {
                return local.load()
            }

            let merged: Set<String>
            if let baseline = lastSyncedBaseline {
                let locallyAdded = localBeforePull.subtracting(baseline)
                let locallyRemoved = baseline.subtracting(localBeforePull)
                merged = remoteIDs.union(locallyAdded).subtracting(locallyRemoved)
            } else {
                merged = localBeforePull.union(remoteIDs)
            }

            if merged != localBeforePull {
                local.save(merged)
            }
            if merged != remoteIDs {
                let pushed = await cloudSync.push(merged, ownerID: ownerID)
                if pushed {
                    lastSyncedBaseline = merged
                }
            } else {
                lastSyncedBaseline = merged
            }
            return merged
        }
    }

    private let local: any FavoriteChannelStoring
    private let ownerID: UUID
    private let cloudSync: any FavoriteCloudSyncing
    private let coordinator = SyncCoordinator()
    private let revisionLock = NSLock()
    private var localRevision = 0

    init(
        local: any FavoriteChannelStoring,
        ownerID: UUID,
        cloudSync: any FavoriteCloudSyncing = SupabaseFavoriteCloudSync()
    ) {
        self.local = local
        self.ownerID = ownerID
        self.cloudSync = cloudSync
    }

    private func nextRevision() -> Int {
        revisionLock.lock()
        localRevision += 1
        let value = localRevision
        revisionLock.unlock()
        return value
    }

    private func currentRevision() -> Int {
        revisionLock.lock()
        let value = localRevision
        revisionLock.unlock()
        return value
    }

    func load() -> Set<String> {
        local.load()
    }

    func save(_ ids: Set<String>) {
        let revision = nextRevision()
        local.save(ids)
        Task { [coordinator, cloudSync, ownerID] in
            await coordinator.enqueuePush(
                revision: revision,
                ids: ids,
                ownerID: ownerID,
                cloudSync: cloudSync
            )
        }
    }

    func syncFromCloud() async -> Set<String> {
        await coordinator.reconcile(
            local: local,
            ownerID: ownerID,
            cloudSync: cloudSync,
            currentRevision: { [weak self] in self?.currentRevision() ?? 0 }
        )
    }
}

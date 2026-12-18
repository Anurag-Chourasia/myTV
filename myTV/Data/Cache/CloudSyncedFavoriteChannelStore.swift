import Foundation

protocol CloudSyncableFavoriteStoring: FavoriteChannelStoring {
    func syncFromCloud() async -> Set<String>
}

final class CloudSyncedFavoriteChannelStore: CloudSyncableFavoriteStoring, @unchecked Sendable {
    private actor SyncCoordinator {
        private var uploadTask: Task<Void, Never>?
        private var hasPendingLocalChanges = false
        private var mutationEpoch = 0

        func markLocalMutation() -> Int {
            mutationEpoch += 1
            hasPendingLocalChanges = true
            return mutationEpoch
        }

        func enqueuePush(
            expectedEpoch: Int,
            ids: Set<String>,
            ownerID: UUID,
            cloudSync: any FavoriteCloudSyncing
        ) {
            let previous = uploadTask
            uploadTask = Task {
                await previous?.value
                guard self.mutationEpoch == expectedEpoch else { return }
                let pushed = await cloudSync.push(ids, ownerID: ownerID)
                if pushed, self.mutationEpoch == expectedEpoch {
                    self.hasPendingLocalChanges = false
                }
            }
        }

        func reconcile(
            local: any FavoriteChannelStoring,
            ownerID: UUID,
            cloudSync: any FavoriteCloudSyncing
        ) async -> Set<String> {
            await uploadTask?.value
            let startEpoch = mutationEpoch
            let localBeforePull = local.load()

            if hasPendingLocalChanges {
                let pushed = await cloudSync.push(localBeforePull, ownerID: ownerID)
                if pushed, mutationEpoch == startEpoch {
                    hasPendingLocalChanges = false
                }
                return local.load()
            }

            guard let remoteIDs = await cloudSync.pull(ownerID: ownerID) else {
                return local.load()
            }
            // If the user mutated favorites while pull was in flight, keep local authoritative.
            guard mutationEpoch == startEpoch else {
                return local.load()
            }
            let merged = localBeforePull.union(remoteIDs)
            if merged != localBeforePull {
                local.save(merged)
            }
            if merged != remoteIDs {
                _ = await cloudSync.push(merged, ownerID: ownerID)
            }
            return merged
        }
    }

    private let local: any FavoriteChannelStoring
    private let ownerID: UUID
    private let cloudSync: any FavoriteCloudSyncing
    private let coordinator = SyncCoordinator()

    init(
        local: any FavoriteChannelStoring,
        ownerID: UUID,
        cloudSync: any FavoriteCloudSyncing = SupabaseFavoriteCloudSync()
    ) {
        self.local = local
        self.ownerID = ownerID
        self.cloudSync = cloudSync
    }

    func load() -> Set<String> {
        local.load()
    }

    func save(_ ids: Set<String>) {
        local.save(ids)
        Task { [coordinator, cloudSync, ownerID] in
            let epoch = await coordinator.markLocalMutation()
            await coordinator.enqueuePush(
                expectedEpoch: epoch,
                ids: ids,
                ownerID: ownerID,
                cloudSync: cloudSync
            )
        }
    }

    func syncFromCloud() async -> Set<String> {
        await coordinator.reconcile(local: local, ownerID: ownerID, cloudSync: cloudSync)
    }
}

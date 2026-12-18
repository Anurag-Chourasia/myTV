import Foundation

protocol FavoriteCloudSyncing: Sendable {
    func pull(ownerID: UUID) async -> Set<String>?
    @discardableResult
    func push(_ ids: Set<String>, ownerID: UUID) async -> Bool
}

struct NoopFavoriteCloudSync: FavoriteCloudSyncing {
    func pull(ownerID: UUID) async -> Set<String>? { nil }
    func push(_ ids: Set<String>, ownerID: UUID) async -> Bool { false }
}

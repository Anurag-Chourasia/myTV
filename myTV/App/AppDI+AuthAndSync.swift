import Foundation
import AuthKit
import AuthKitUI
import AuthKitSupabase

extension AppDI {
    func resolveAuthBackend(_ config: AppAuthConfiguration) -> any AuthBackend {
        let rawBackend = rawAuthBackendFactory(config)
        #if targetEnvironment(macCatalyst)
        let backend: any AuthBackend = MacCatalystOAuthAuthBackend(inner: rawBackend)
        #else
        let backend = rawBackend
        #endif
        setActiveAuthBackend(backend)
        return backend
    }

    func setActiveAuthBackend(_ backend: any AuthBackend) {
        backendLock.lock()
        activeAuthBackend = backend
        backendLock.unlock()
    }

    func currentAccessToken(for ownerID: UUID) async -> String? {
        backendLock.lock()
        let backend = activeAuthBackend
        backendLock.unlock()
        guard let snapshot = try? await backend?.currentSessionSnapshot(),
              snapshot.userID == ownerID else {
            return nil
        }
        return snapshot.accessToken
    }

    func makeFavoritesStore(ownerID: UUID?) -> any FavoriteChannelStoring {
        let localFavorites = FavoriteChannelStore(ownerID: ownerID)
        guard let ownerID else { return localFavorites }
        let cloudSync = SupabaseFavoriteCloudSync(
            accessTokenProvider: { [weak self] in
                await self?.currentAccessToken(for: ownerID)
            }
        )
        return CloudSyncedFavoriteChannelStore(
            local: localFavorites,
            ownerID: ownerID,
            cloudSync: cloudSync
        )
    }

    func makePreferencesSync(ownerID: UUID?) -> any UserPreferencesSyncing {
        guard let ownerID else { return NoopUserPreferencesSync() }
        return SupabaseUserPreferencesSync(
            accessTokenProvider: { [weak self] in
                await self?.currentAccessToken(for: ownerID)
            }
        )
    }
}

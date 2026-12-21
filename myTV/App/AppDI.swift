//
//  AppDI.swift
//  myTV
//
//  Created by Anurag Chourasia on 23/01/26.
//

import Foundation
import CommonNetworkingKit
import FoundationKit
import UIComponentsKit
import AuthKit
import AuthKitUI
import AuthKitSupabase

final class AppDI: @unchecked Sendable {

    static let shared = AppDI()

    private let rawAuthBackendFactory: AuthBackendFactory
    private let backendLock = NSLock()
    private var activeAuthBackend: (any AuthBackend)?

    lazy var authBackendFactory: AuthBackendFactory = { [weak self] config in
        guard let self else { return SupabaseBackendFactory.make(configuration: config) }
        let rawBackend = self.rawAuthBackendFactory(config)
        #if targetEnvironment(macCatalyst)
        let backend: any AuthBackend = MacCatalystOAuthAuthBackend(inner: rawBackend)
        #else
        let backend = rawBackend
        #endif
        self.setActiveAuthBackend(backend)
        return backend
    }

    init(
        authBackendFactory: @escaping AuthBackendFactory = SupabaseBackendFactory.make
    ) {
        self.rawAuthBackendFactory = authBackendFactory
    }

    private func setActiveAuthBackend(_ backend: any AuthBackend) {
        backendLock.lock()
        activeAuthBackend = backend
        backendLock.unlock()
    }

    private func currentAccessToken(for ownerID: UUID) async -> String? {
        backendLock.lock()
        let backend = activeAuthBackend
        backendLock.unlock()
        guard let snapshot = try? await backend?.currentSessionSnapshot(),
              snapshot.userID == ownerID else {
            return nil
        }
        return snapshot.accessToken
    }

    private lazy var haptics: HapticService =
            HapticServiceImpl()

    private lazy var reachability: ReachabilityService = ReachabilityServiceImpl()
    private lazy var imageCache: ImageCache = DefaultImageCache.shared
    private lazy var imageDataLoader: any ImageDataLoading = DefaultImageDataLoading()
    private lazy var clock: any AppClock = SystemClock()
    private lazy var mainQueue: any MainQueueDispatching = MainQueueDispatcher()
    private lazy var logger: any AppLogger = UnifiedLogger(subsystem: "com.mytv.app", category: "lifecycle")
    private lazy var byteFormatter: any ByteCountFormatting = ByteCountFormatterFactory.make()
    private lazy var streamHealthChecker: any StreamHealthChecking = URLSessionStreamHealthChecker()

    func makeChannelRepository() -> any ChannelRepository {
        #if DEBUG
        if let scenario = AppRuntime.stubScenario { return DeveloperStubRepository(scenario: scenario) }
        #endif
        return ChannelRepositoryImpl(
            api: IPTVAPIServiceImpl(client: CommonNetworkingHTTPClient()),
            cache: ChannelDiskCache(byteFormatter: byteFormatter, logger: logger, clock: clock)
        )
    }

    private var cachedChannelListViewModel: ChannelListViewModel?
    private var cachedOwnerID: UUID?
    private var cachedScenario: String?
    private var hasActiveCache = false

    @MainActor
    func makeChannelListViewModel(
        favorites: (any FavoriteChannelStoring)? = nil,
        ownerID: UUID? = nil
    ) -> ChannelListViewModel {
        let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        if !isTesting, favorites == nil, let cached = cachedChannelListViewModel,
           cachedOwnerID == ownerID, cachedScenario == AppRuntime.stubScenario, hasActiveCache {
            return cached
        }
        let repository = makeChannelRepository()
        let fetchChannels = DefaultFetchChannelsUseCase(repository: repository)
        let filterChannels = DefaultFilterChannelsUseCase()
        let manageCache = DefaultManageChannelCacheUseCase(repository: repository)
        let localFavorites = FavoriteChannelStore(ownerID: ownerID)
        let resolvedFavorites: any FavoriteChannelStoring = favorites ?? {
            if let ownerID {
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
            return localFavorites
        }()
        let recentStore = RecentChannelStore(ownerID: ownerID)
        let filterStore = FilterPreferencesStore(ownerID: ownerID)
        let preferencesSync: any UserPreferencesSyncing = {
            if let ownerID {
                return SupabaseUserPreferencesSync(
                    accessTokenProvider: { [weak self] in
                        await self?.currentAccessToken(for: ownerID)
                    }
                )
            }
            return NoopUserPreferencesSync()
        }()
        let vm = ChannelListViewModel(
            fetchChannels: fetchChannels,
            filterChannels: filterChannels,
            manageCache: manageCache,
            reachability: reachability,
            haptics: haptics,
            favorites: resolvedFavorites,
            imageCache: imageCache,
            recentStore: recentStore,
            filterStore: filterStore,
            preferencesSync: preferencesSync
        )
        if favorites == nil {
            cachedChannelListViewModel = vm
            cachedOwnerID = ownerID
            cachedScenario = AppRuntime.stubScenario
            hasActiveCache = true
        }
        return vm
    }

    @MainActor
    func makeStreamListViewModel() -> StreamListViewModel {
        let fetchStreams = DefaultFetchStreamsForChannelUseCase(
            repository: makeChannelRepository()
        )
        return StreamListViewModel(
            fetchStreams: fetchStreams,
            reachability: reachability,
            haptics: haptics,
            healthChecker: streamHealthChecker,
            onChannelPlayed: { [weak self] channelId in
                self?.cachedChannelListViewModel?.recordRecentChannel(channelId)
            }
        )
    }

    func makeManageChannelCacheUseCase() -> any ManageChannelCacheUseCase {
        DefaultManageChannelCacheUseCase(repository: makeChannelRepository())
    }

    func makeFilterChannelsUseCase() -> any FilterChannelsUseCase {
        DefaultFilterChannelsUseCase()
    }

    @MainActor
    func makeAboutViewModel() -> AboutViewModel {
        return AboutViewModel(
            reachability: reachability,
            haptics: haptics
        )
    }

    func getHaptics() -> HapticService {
        haptics
    }

    func getImageCache() -> ImageCache {
        imageCache
    }

    func getImageDataLoader() -> any ImageDataLoading {
        imageDataLoader
    }

    func getClock() -> any AppClock {
        clock
    }

    func getMainQueue() -> any MainQueueDispatching {
        mainQueue
    }

    func getLogger() -> any AppLogger {
        logger
    }

    func getByteFormatter() -> any ByteCountFormatting {
        byteFormatter
    }
}

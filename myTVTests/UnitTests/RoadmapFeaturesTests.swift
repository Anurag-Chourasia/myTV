import XCTest
@testable import myTV

private struct MockStreamHealthChecker: StreamHealthChecking {
    let statuses: [String: StreamHealthStatus]

    func checkHealth(for url: URL) async -> StreamHealthStatus {
        statuses[url.absoluteString] ?? .unreachable
    }
}

private struct StubFetchStreamsUseCase: FetchStreamsForChannelUseCase {
    let streams: [myTV.Stream]
    func execute(channelId: String) async throws -> [myTV.Stream] { streams }
}

private actor MockFavoriteCloudSync: FavoriteCloudSyncing {
    private var remoteIDs: Set<String>?
    private(set) var pushedBatches: [Set<String>] = []

    init(remoteIDs: Set<String>? = nil) {
        self.remoteIDs = remoteIDs
    }

    func pull(ownerID: UUID) async -> Set<String>? {
        remoteIDs
    }

    func push(_ ids: Set<String>, ownerID: UUID) async -> Bool {
        pushedBatches.append(ids)
        remoteIDs = ids
        return true
    }
}

private final class StubURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.requestHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.unknown))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

final class RoadmapFeaturesTests: XCTestCase {

    func testStreamHealthStatusBadgeFormatting() {
        XCTAssertNil(StreamHealthStatus.unknown.badgeText)
        XCTAssertEqual(StreamHealthStatus.checking.badgeText, "Checking")
        XCTAssertEqual(StreamHealthStatus.healthy(latencyMs: 120).badgeText, "120 ms")
        XCTAssertEqual(StreamHealthStatus.degraded(latencyMs: 950).badgeText, "Slow 950 ms")
        XCTAssertEqual(StreamHealthStatus.unreachable.badgeText, "Offline")
    }

    @MainActor
    func testStreamListViewModelPopulatesHealthStatus() async {
        let streams = [
            myTV.Stream(id: "s1", title: "HD", url: "https://example.com/hd.m3u8", quality: "1080p"),
            myTV.Stream(id: "s2", title: "Backup", url: "https://example.com/sd.m3u8", quality: "480p")
        ]
        let checker = MockStreamHealthChecker(statuses: [
            "https://example.com/hd.m3u8": .healthy(latencyMs: 85),
            "https://example.com/sd.m3u8": .unreachable
        ])
        let vm = StreamListViewModel(
            fetchStreams: StubFetchStreamsUseCase(streams: streams),
            reachability: ReachabilityServiceImpl(),
            haptics: HapticServiceImpl(),
            healthChecker: checker
        )

        await vm.loadStreams(channelId: "ch1")
        try? await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertEqual(vm.streamHealth[streams[0].id], .healthy(latencyMs: 85))
        XCTAssertEqual(vm.streamHealth[streams[1].id], .unreachable)
    }

    func testCloudSyncedFavoriteStoreMergesLocalAndRemote() async {
        let local = InMemoryFavoriteChannelStore(ids: ["ch-local"])
        let cloud = MockFavoriteCloudSync(remoteIDs: ["ch-remote"])
        let owner = UUID()
        let store = CloudSyncedFavoriteChannelStore(local: local, ownerID: owner, cloudSync: cloud)

        let merged = await store.syncFromCloud()

        XCTAssertEqual(merged, Set(["ch-local", "ch-remote"]))
        XCTAssertEqual(local.load(), Set(["ch-local", "ch-remote"]))
        let pushed = await cloud.pushedBatches
        XCTAssertEqual(pushed.last, Set(["ch-local", "ch-remote"]))
    }

    func testTwoDeviceCloudFavoritesSync() async {
        let sharedCloud = MockFavoriteCloudSync(remoteIDs: [])
        let owner = UUID()
        let deviceALocal = InMemoryFavoriteChannelStore(ids: ["ch-1", "ch-2"])
        let deviceBLocal = InMemoryFavoriteChannelStore(ids: [])

        let deviceA = CloudSyncedFavoriteChannelStore(local: deviceALocal, ownerID: owner, cloudSync: sharedCloud)
        let deviceB = CloudSyncedFavoriteChannelStore(local: deviceBLocal, ownerID: owner, cloudSync: sharedCloud)

        // Device A pushes existing local favorites on first launch
        let afterA = await deviceA.syncFromCloud()
        XCTAssertEqual(afterA, Set(["ch-1", "ch-2"]))

        // Device B pulls Device A's favorites
        let afterB = await deviceB.syncFromCloud()
        XCTAssertEqual(afterB, Set(["ch-1", "ch-2"]))
        XCTAssertEqual(deviceBLocal.load(), Set(["ch-1", "ch-2"]))

        // Device A favorites a new channel; Device B receives it on next sync
        deviceA.save(Set(["ch-1", "ch-2", "ch-3"]))
        try? await Task.sleep(nanoseconds: 100_000_000)
        let syncedB = await deviceB.syncFromCloud()
        XCTAssertEqual(syncedB, Set(["ch-1", "ch-2", "ch-3"]))
    }

    func testURLSessionStreamHealthCheckerHeadFallbackAndFailure() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        let session = URLSession(configuration: config)
        let checker = URLSessionStreamHealthChecker(session: session, cacheTTL: 0)

        let okURL = try XCTUnwrap(URL(string: "https://iptv.example.com/live.m3u8"))
        StubURLProtocol.requestHandler = { request in
            let code = request.httpMethod == "HEAD" ? 403 : 200
            let resp = try XCTUnwrap(HTTPURLResponse(url: okURL, statusCode: code, httpVersion: nil, headerFields: nil))
            return (resp, Data())
        }
        let okStatus = await checker.checkHealth(for: okURL)
        if case .healthy = okStatus { } else {
            XCTFail("Expected .healthy after HEAD 403 -> GET 200 fallback, got \(okStatus)")
        }

        let deadURL = try XCTUnwrap(URL(string: "https://iptv.example.com/dead.m3u8"))
        StubURLProtocol.requestHandler = { _ in
            throw URLError(.cannotFindHost)
        }
        let deadStatus = await checker.checkHealth(for: deadURL)
        XCTAssertEqual(deadStatus, .unreachable)
    }

    @MainActor
    func testDismissPlayerKeepsPlayerAliveWhilePictureInPictureActive() {
        let streams = [
            myTV.Stream(id: "s1", title: "HD", url: "https://example.com/hd.m3u8", quality: "1080p")
        ]
        let vm = StreamListViewModel(
            fetchStreams: StubFetchStreamsUseCase(streams: streams),
            reachability: ReachabilityServiceImpl(),
            haptics: HapticServiceImpl()
        )
        vm.playWithFallback(startingFrom: streams[0], allStreams: streams)
        XCTAssertNotNil(vm.player)

        vm.setPictureInPictureActive(true)
        vm.dismissPlayer()

        XCTAssertFalse(vm.isPresentingPlayer)
        XCTAssertNotNil(vm.player)

        vm.restoreFromPictureInPicture()
        XCTAssertTrue(vm.isPresentingPlayer)

        vm.isPresentingPlayer = false
        vm.setPictureInPictureActive(false)
        XCTAssertNil(vm.player)
    }

    @MainActor
    func testStartingNewChannelTearsDownPreviousActivePlayer() {
        let s1 = [myTV.Stream(id: "s1", title: "Ch1", url: "https://example.com/1.m3u8", quality: "1080p")]
        let s2 = [myTV.Stream(id: "s2", title: "Ch2", url: "https://example.com/2.m3u8", quality: "1080p")]
        let vm1 = StreamListViewModel(
            fetchStreams: StubFetchStreamsUseCase(streams: s1),
            reachability: ReachabilityServiceImpl(),
            haptics: HapticServiceImpl()
        )
        let vm2 = StreamListViewModel(
            fetchStreams: StubFetchStreamsUseCase(streams: s2),
            reachability: ReachabilityServiceImpl(),
            haptics: HapticServiceImpl()
        )

        vm1.playWithFallback(startingFrom: s1[0], allStreams: s1)
        vm1.setPictureInPictureActive(true)
        vm1.dismissPlayer()
        XCTAssertNotNil(vm1.player)

        vm2.playWithFallback(startingFrom: s2[0], allStreams: s2)
        XCTAssertNil(vm1.player)
        XCTAssertFalse(vm1.isPictureInPictureActive)
        XCTAssertNotNil(vm2.player)
    }

    func testRecentChannelStoreCapsAtTenAndDeduplicates() {
        var ids: [String] = []
        for idx in 1...12 {
            ids = RecentChannelStore.record("ch-\(idx)", into: ids)
        }
        XCTAssertEqual(ids.count, 10)
        XCTAssertEqual(ids.first, "ch-12")
        XCTAssertEqual(ids.last, "ch-3")

        ids = RecentChannelStore.record("ch-5", into: ids)
        XCTAssertEqual(ids.count, 10)
        XCTAssertEqual(ids.first, "ch-5")
        XCTAssertEqual(ids.filter { $0 == "ch-5" }.count, 1)
    }

    @MainActor
    func testPreferencesAndRecentsSyncAcrossDevices() async {
        let syncMock = MockPreferencesSync()
        let repo = StubChannelRepository()
        let deviceA = ChannelListViewModel(
            fetchChannels: DefaultFetchChannelsUseCase(repository: repo),
            reachability: ReachabilityServiceImpl(),
            haptics: HapticServiceImpl(),
            recentStore: InMemoryRecentChannelStore(),
            preferencesSync: syncMock
        )
        deviceA.setGrouping(.country)
        deviceA.setLayout(.grid)
        deviceA.selectedCountries = ["IN", "US"]
        deviceA.hideUnavailableStreams = true
        deviceA.recordRecentChannel("ch-99")
        try? await Task.sleep(nanoseconds: 100_000_000)

        let deviceB = ChannelListViewModel(
            fetchChannels: DefaultFetchChannelsUseCase(repository: repo),
            reachability: ReachabilityServiceImpl(),
            haptics: HapticServiceImpl(),
            recentStore: InMemoryRecentChannelStore(),
            preferencesSync: syncMock
        )
        await deviceB.syncCloudPreferencesIfNeeded()

        XCTAssertEqual(deviceB.grouping, .country)
        XCTAssertEqual(deviceB.layout, .grid)
        XCTAssertEqual(deviceB.selectedCountries, Set(["IN", "US"]))
        XCTAssertTrue(deviceB.hideUnavailableStreams)
        XCTAssertEqual(deviceB.recentChannelIDs, ["ch-99"])
    }

    func testFavoriteDeletionAfterBaselineDoesNotResurrect() async {
        let owner = UUID()
        let cloud = MockCloudFavoritesStore(initial: ["ch-1", "ch-2"])
        let local = InMemoryFavoriteChannelStore()
        let store = CloudSyncedFavoriteChannelStore(local: local, ownerID: owner, cloudSync: cloud)

        let synced = await store.syncFromCloud()
        XCTAssertEqual(synced, Set(["ch-1", "ch-2"]))

        store.save(["ch-1"])
        let afterDelete = await store.syncFromCloud()
        XCTAssertEqual(afterDelete, Set(["ch-1"]))
    }

    @MainActor
    func testPreferencesPullDoesNotOverwriteUnsyncedLocalEdit() async {
        let failingSync = FailingPushPreferencesSync(
            remote: UserPreferencesSnapshot(
                recentChannelIds: ["old"],
                grouping: ChannelGrouping.name.rawValue,
                sectionSort: ChannelSortOrder.ascending.rawValue,
                channelSort: ChannelSortOrder.ascending.rawValue,
                layout: ChannelLayout.list.rawValue,
                appearance: "light",
                selectedCountries: ["GB"],
                selectedCategories: [],
                hideUnavailableStreams: false
            )
        )
        let repo = StubChannelRepository()
        let vm = ChannelListViewModel(
            fetchChannels: DefaultFetchChannelsUseCase(repository: repo),
            reachability: ReachabilityServiceImpl(),
            haptics: HapticServiceImpl(),
            recentStore: InMemoryRecentChannelStore(),
            preferencesSync: failingSync
        )
        vm.selectedCountries = ["IN"]
        await vm.syncCloudPreferencesIfNeeded()
        XCTAssertEqual(vm.selectedCountries, Set(["IN"]))
    }

    func testFilterPreferencesStorePersistsPerOwner() {
        let suiteName = "mytv.filter.prefs.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let ownerA = UUID()
        let ownerB = UUID()
        let storeA = FilterPreferencesStore(defaults: defaults, ownerID: ownerA)
        let storeB = FilterPreferencesStore(defaults: defaults, ownerID: ownerB)

        storeA.save(countries: ["IN"], categories: ["News"], hideUnavailable: true)
        let loadedA = storeA.load()
        let loadedB = storeB.load()
        XCTAssertEqual(loadedA.countries, Set(["IN"]))
        XCTAssertEqual(loadedA.categories, Set(["News"]))
        XCTAssertTrue(loadedA.hideUnavailable)
        XCTAssertTrue(loadedB.countries.isEmpty)
        XCTAssertFalse(loadedB.hideUnavailable)
    }

    func testSupabaseFavoriteAndPreferencesSyncHTTPRoundTrip() async {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [SupabaseSyncStubURLProtocol.self]
        let session = URLSession(configuration: config)

        let favSync = SupabaseFavoriteCloudSync(
            session: session,
            baseURLString: "https://example.supabase.co/",
            apiKey: "test-anon-key",
            accessTokenProvider: { "jwt-token" }
        )
        let pushedFav = await favSync.push(["ch-1", "ch-2"], ownerID: UUID())
        XCTAssertTrue(pushedFav)
        let pulledFav = await favSync.pull(ownerID: UUID())
        XCTAssertEqual(pulledFav, Set(["ch-1", "ch-2"]))

        let prefSync = SupabaseUserPreferencesSync(
            session: session,
            baseURLString: "https://example.supabase.co/",
            apiKey: "test-anon-key",
            accessTokenProvider: { "jwt-token" }
        )
        let snapshot = UserPreferencesSnapshot(
            recentChannelIds: ["ch-1"],
            grouping: ChannelGrouping.name.rawValue,
            sectionSort: ChannelSortOrder.ascending.rawValue,
            channelSort: ChannelSortOrder.ascending.rawValue,
            layout: ChannelLayout.grid.rawValue,
            appearance: "dark",
            selectedCountries: ["IN"],
            selectedCategories: ["News"],
            hideUnavailableStreams: true
        )
        let pushedPref = await prefSync.push(snapshot)
        XCTAssertTrue(pushedPref)
        let pulledPref = await prefSync.pull()
        XCTAssertEqual(pulledPref, snapshot)

        let missingConfig = SupabaseFavoriteCloudSync(
            session: session,
            baseURLString: "$(SUPABASE_URL)",
            apiKey: "k",
            accessTokenProvider: { "jwt" }
        )
        let nilPull = await missingConfig.pull(ownerID: UUID())
        XCTAssertNil(nilPull)
        let falsePush = await missingConfig.push(["a"], ownerID: UUID())
        XCTAssertFalse(falsePush)
    }
}

private final class SupabaseSyncStubURLProtocol: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    private static var storedMetadata: [String: Any] = [:]

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else { return }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
        Self.lock.lock()
        if request.httpMethod == "PUT" {
            let bodyData = request.httpBody ?? request.httpBodyStream.map { stream -> Data in
                stream.open()
                defer { stream.close() }
                var data = Data()
                var buffer = [UInt8](repeating: 0, count: 4096)
                while stream.hasBytesAvailable {
                    let count = stream.read(&buffer, maxLength: buffer.count)
                    if count > 0 { data.append(buffer, count: count) } else { break }
                }
                return data
            }
            if let bodyData,
               let json = try? JSONSerialization.jsonObject(with: bodyData) as? [String: Any],
               let meta = json["data"] as? [String: Any] {
                for (key, value) in meta { Self.storedMetadata[key] = value }
            }
            Self.lock.unlock()
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data("{}".utf8))
            client?.urlProtocolDidFinishLoading(self)
            return
        }
        let body = (try? JSONSerialization.data(withJSONObject: ["user_metadata": Self.storedMetadata])) ?? Data()
        Self.lock.unlock()
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

private actor MockCloudFavoritesStore: FavoriteCloudSyncing {
    private var stored: Set<String>
    init(initial: Set<String>) { self.stored = initial }
    func pull(ownerID: UUID) async -> Set<String>? { stored }
    func push(_ ids: Set<String>, ownerID: UUID) async -> Bool { stored = ids; return true }
}

private actor FailingPushPreferencesSync: UserPreferencesSyncing {
    private let remote: UserPreferencesSnapshot
    init(remote: UserPreferencesSnapshot) { self.remote = remote }
    func pull() async -> UserPreferencesSnapshot? { remote }
    func push(_ snapshot: UserPreferencesSnapshot) async -> Bool { false }
}

private actor MockPreferencesSync: UserPreferencesSyncing {
    private var stored: UserPreferencesSnapshot?

    func pull() async -> UserPreferencesSnapshot? {
        stored
    }

    func push(_ snapshot: UserPreferencesSnapshot) async -> Bool {
        stored = snapshot
        return true
    }
}

private struct StubChannelRepository: ChannelRepository {
    func fetchChannels() async throws -> [Channel] { [] }
    func fetchStreams(channelId: String) async throws -> [myTV.Stream] { [] }
    func clearCache() {}
}

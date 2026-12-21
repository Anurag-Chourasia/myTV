//
//  ChannelListViewModel.swift
//  myTV
//
//  Created by Anurag Chourasia on 23/01/26.
//

import LocalizationKit
import Foundation
import Combine
import SwiftUI
import UIComponentsKit

@MainActor
final class ChannelListViewModel: ObservableObject {

    // MARK: - UI State
    enum UIState {
        case loading
        case loaded
        case empty
        case error(String)
    }

    typealias Grouping = ChannelGrouping
    typealias SortOrder = ChannelSortOrder
    typealias ChannelScope = myTV.ChannelScope
    typealias Scope = ChannelScope

    enum ToolbarAction {
        case clearCache
        case clearFilters
        case removeFavorites
    }

    enum GridAlert: Identifiable {
        case autoList
        case gridUnavailable

        var id: String {
            switch self {
            case .autoList: return "autoList"
            case .gridUnavailable: return "gridUnavailable"
            }
        }
    }

    // MARK: - Published
    @Published var state: UIState = .loading
    @Published var groupedResult: [(String, [Channel])] = []
    @Published var channels: [Channel] = []
    @Published var debouncedSearchText = ""
    @Published var searchText = ""
    @Published var channelScope: ChannelScope = .all
    @Published var grouping: Grouping = .name
    @Published var sectionSort: SortOrder = .ascending
    @Published var channelSort: SortOrder = .ascending
    @Published var selectedCountries: Set<String> = [] {
        didSet { persistAndSyncFilters() }
    }
    @Published var selectedCategories: Set<String> = [] {
        didSet { persistAndSyncFilters() }
    }
    @Published var hideUnavailableStreams = false {
        didSet { persistAndSyncFilters() }
    }
    @Published var recentChannelIDs: [String] = []
    @Published var favoriteChannelIDs: Set<String> = [] {
        didSet {
            if !isApplyingCloudSync {
                favorites.save(favoriteChannelIDs)
            }
        }
    }
    private var isApplyingCloudSync = false
    @Published var showOfflineBanner = false
    @Published var showAlertDialog = false
    @Published var pendingAction: ToolbarAction?
    @Published var gridAlert: GridAlert?
    @Published var layout: ChannelLayout = .list

    // MARK: - AppStorage
    @AppStorage("channelGrouping") var storedGroupingRaw = Grouping.name.rawValue
    @AppStorage("sectionSort") var storedSectionSortRaw = SortOrder.ascending.rawValue
    @AppStorage("channelSort") var storedChannelSortRaw = SortOrder.ascending.rawValue
    @AppStorage("channelLayout") var storedLayoutRaw = ChannelLayout.list.rawValue
    @AppStorage("appAppearance") var storedAppearanceRaw = "system"

    // MARK: - Dependencies
    private let fetchChannels: any FetchChannelsUseCase
    let filterChannels: any FilterChannelsUseCase
    let manageCache: (any ManageChannelCacheUseCase)?
    let reachability: ReachabilityService
    let haptics: HapticService
    private let favorites: any FavoriteChannelStoring
    let imageCache: ImageCache
    private let recentStore: any RecentChannelStoring
    private let filterStore: FilterPreferencesStore?
    private let preferencesSync: any UserPreferencesSyncing
    private var prefsPushTask: Task<Void, Never>?
    private var preferencesRevision = 0
    private var hasUnsyncedPreferences = false

    var cancellables = Set<AnyCancellable>()

    // MARK: - Init
    init(
        fetchChannels: any FetchChannelsUseCase,
        filterChannels: any FilterChannelsUseCase = DefaultFilterChannelsUseCase(),
        manageCache: (any ManageChannelCacheUseCase)? = nil,
        reachability: ReachabilityService,
        haptics: HapticService,
        favorites: any FavoriteChannelStoring = InMemoryFavoriteChannelStore(),
        imageCache: ImageCache = DefaultImageCache.shared,
        recentStore: any RecentChannelStoring = InMemoryRecentChannelStore(),
        filterStore: FilterPreferencesStore? = nil,
        preferencesSync: any UserPreferencesSyncing = NoopUserPreferencesSync()
    ) {
        self.fetchChannels = fetchChannels
        self.filterChannels = filterChannels
        self.manageCache = manageCache
        self.reachability = reachability
        self.haptics = haptics
        self.favorites = favorites
        self.imageCache = imageCache
        self.recentStore = recentStore
        self.filterStore = filterStore
        self.preferencesSync = preferencesSync
        self.isApplyingCloudSync = true
        self.favoriteChannelIDs = favorites.load()
        self.recentChannelIDs = recentStore.load()
        if let savedFilters = filterStore?.load() {
            self.selectedCountries = savedFilters.countries
            self.selectedCategories = savedFilters.categories
            self.hideUnavailableStreams = savedFilters.hideUnavailable
        }
        self.isApplyingCloudSync = false

        self.grouping = Grouping(rawValue: storedGroupingRaw) ?? .name
        self.sectionSort = SortOrder(rawValue: storedSectionSortRaw) ?? .ascending
        self.channelSort = SortOrder(rawValue: storedChannelSortRaw) ?? .ascending
        self.layout = ChannelLayout(rawValue: storedLayoutRaw) ?? .list

        observeReachability()
        setupDebouncedSearch()
        setupFilteringPipeline()
    }

    // MARK: - Load
    func load() async {
        await syncCloudState()
        guard channels.isEmpty else { return }
        state = .loading
        do {
            let result = try await fetchChannels.execute()
            self.channels = result
            self.state = result.isEmpty ? .empty : .loaded
        } catch {
            self.channels = []
            self.state = .error(error.localizedDescription)
        }
    }

    var recentSectionTitle: String { String(localized: "Recently Watched") }

    var recentChannels: [Channel] {
        guard !recentChannelIDs.isEmpty, !channels.isEmpty else { return [] }
        let byID = Dictionary(uniqueKeysWithValues: channels.map { ($0.id, $0) })
        return recentChannelIDs.compactMap { byID[$0] }
    }

    func recordRecentChannel(_ channelID: String) {
        let updated = RecentChannelStore.record(channelID, into: recentChannelIDs)
        recentChannelIDs = updated
        recentStore.save(updated)
        schedulePreferencesPush()
    }

    func syncCloudState() async {
        await syncCloudFavoritesIfNeeded()
        await syncCloudPreferencesIfNeeded()
    }

    func syncCloudFavoritesIfNeeded() async {
        guard let cloudStore = favorites as? any CloudSyncableFavoriteStoring else { return }
        let merged = await cloudStore.syncFromCloud()
        if merged != favoriteChannelIDs {
            isApplyingCloudSync = true
            favoriteChannelIDs = merged
            isApplyingCloudSync = false
        }
    }

    func syncCloudPreferencesIfNeeded() async {
        await prefsPushTask?.value
        let startRevision = preferencesRevision
        if hasUnsyncedPreferences {
            let pushed = await preferencesSync.push(currentPreferencesSnapshot())
            if pushed, preferencesRevision == startRevision {
                hasUnsyncedPreferences = false
            }
            return
        }
        if let remote = await preferencesSync.pull() {
            guard preferencesRevision == startRevision else { return }
            applyRemotePreferences(remote)
        } else {
            let pushed = await preferencesSync.push(currentPreferencesSnapshot())
            if pushed, preferencesRevision == startRevision {
                hasUnsyncedPreferences = false
            }
        }
    }

    func schedulePreferencesPush() {
        preferencesRevision += 1
        hasUnsyncedPreferences = true
        let expectedRevision = preferencesRevision
        prefsPushTask?.cancel()
        let snapshot = currentPreferencesSnapshot()
        prefsPushTask = Task { [weak self, preferencesSync] in
            let pushed = await preferencesSync.push(snapshot)
            if pushed, let self, self.preferencesRevision == expectedRevision {
                self.hasUnsyncedPreferences = false
            }
        }
    }

    private func persistAndSyncFilters() {
        guard !isApplyingCloudSync else { return }
        filterStore?.save(
            countries: selectedCountries,
            categories: selectedCategories,
            hideUnavailable: hideUnavailableStreams
        )
        schedulePreferencesPush()
    }

    private func currentPreferencesSnapshot() -> UserPreferencesSnapshot {
        UserPreferencesSnapshot(
            recentChannelIds: recentChannelIDs,
            grouping: storedGroupingRaw,
            sectionSort: storedSectionSortRaw,
            channelSort: storedChannelSortRaw,
            layout: storedLayoutRaw,
            appearance: storedAppearanceRaw,
            selectedCountries: selectedCountries.sorted(),
            selectedCategories: selectedCategories.sorted(),
            hideUnavailableStreams: hideUnavailableStreams
        )
    }

    private func applyRemotePreferences(_ remote: UserPreferencesSnapshot) {
        isApplyingCloudSync = true
        defer { isApplyingCloudSync = false }

        if !remote.recentChannelIds.isEmpty {
            var mergedRecents = recentChannelIDs
            for id in remote.recentChannelIds.reversed() {
                mergedRecents = RecentChannelStore.record(id, into: mergedRecents)
            }
            recentChannelIDs = mergedRecents
            recentStore.save(mergedRecents)
        }

        if let g = Grouping(rawValue: remote.grouping), g != grouping {
            grouping = g
            storedGroupingRaw = g.rawValue
        }
        if let ss = SortOrder(rawValue: remote.sectionSort), ss != sectionSort {
            sectionSort = ss
            storedSectionSortRaw = ss.rawValue
        }
        if let cs = SortOrder(rawValue: remote.channelSort), cs != channelSort {
            channelSort = cs
            storedChannelSortRaw = cs.rawValue
        }
        if let l = ChannelLayout(rawValue: remote.layout), l != layout {
            layout = l
            storedLayoutRaw = l.rawValue
        }
        if storedAppearanceRaw != remote.appearance {
            storedAppearanceRaw = remote.appearance
        }
        selectedCountries = Set(remote.selectedCountries)
        selectedCategories = Set(remote.selectedCategories)
        hideUnavailableStreams = remote.hideUnavailableStreams
        filterStore?.save(
            countries: selectedCountries,
            categories: selectedCategories,
            hideUnavailable: hideUnavailableStreams
        )
    }

    func reload() async {
        channels = []
        await load()
    }

    private func observeReachability() {
        showOfflineBanner = !reachability.isOnline
        reachability.isOnlinePublisher
            .receive(on: RunLoop.main)
            .sink { [weak self] online in
                self?.showOfflineBanner = !online
            }
            .store(in: &cancellables)
    }

    private func setupDebouncedSearch() {
        $searchText
            .debounce(for: .milliseconds(200), scheduler: RunLoop.main)
            .removeDuplicates()
            .assign(to: &$debouncedSearchText)
    }

    private func setupFilteringPipeline() {
        let base = Publishers.CombineLatest4($channels, $debouncedSearchText, $selectedCountries, $selectedCategories)
        let extras = Publishers.CombineLatest4($grouping, $favoriteChannelIDs, $channelScope, $hideUnavailableStreams)
        let sorting = Publishers.CombineLatest($sectionSort, $channelSort)
        let filter = filterChannels

        Publishers.CombineLatest3(base, extras, sorting)
            .map { base, extras, sorting in
                filter.execute(
                    channels: base.0, query: base.1, categories: base.3,
                    countries: base.2, scope: extras.2, favorites: extras.1,
                    hideUnavailableStreams: extras.3, grouping: extras.0,
                    sectionSort: sorting.0, channelSort: sorting.1
                )
            }
            .assign(to: &$groupedResult)
    }
}

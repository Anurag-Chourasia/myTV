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
    var isApplyingCloudSync = false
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
    let favorites: any FavoriteChannelStoring
    let imageCache: ImageCache
    let recentStore: any RecentChannelStoring
    let filterStore: FilterPreferencesStore?
    let preferencesSync: any UserPreferencesSyncing
    var prefsPushTask: Task<Void, Never>?
    var preferencesRevision = 0
    var hasUnsyncedPreferences = false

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

    func reload() async {
        channels = []
        await load()
    }
}

import Combine
import Foundation
import UIComponentsKit

extension ChannelListViewModel {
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

    func persistAndSyncFilters() {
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

        if let groupingValue = Grouping(rawValue: remote.grouping), groupingValue != grouping {
            grouping = groupingValue
            storedGroupingRaw = groupingValue.rawValue
        }
        if let sectionOrder = SortOrder(rawValue: remote.sectionSort), sectionOrder != sectionSort {
            sectionSort = sectionOrder
            storedSectionSortRaw = sectionOrder.rawValue
        }
        if let channelOrder = SortOrder(rawValue: remote.channelSort), channelOrder != channelSort {
            channelSort = channelOrder
            storedChannelSortRaw = channelOrder.rawValue
        }
        if let layoutValue = ChannelLayout(rawValue: remote.layout), layoutValue != layout {
            layout = layoutValue
            storedLayoutRaw = layoutValue.rawValue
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

    func observeReachability() {
        showOfflineBanner = !reachability.isOnline
        reachability.isOnlinePublisher
            .receive(on: RunLoop.main)
            .sink { [weak self] online in
                self?.showOfflineBanner = !online
            }
            .store(in: &cancellables)
    }

    func setupDebouncedSearch() {
        $searchText
            .debounce(for: .milliseconds(200), scheduler: RunLoop.main)
            .removeDuplicates()
            .assign(to: &$debouncedSearchText)
    }

    func setupFilteringPipeline() {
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

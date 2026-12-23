//
//  ChannelListViewModel+Actions.swift
//  myTV
//
//  Created by Anurag Chourasia on 23/01/26.
//

import LocalizationKit
import Foundation
import UIComponentsKit

extension ChannelListViewModel {
    func toggleFavorite(_ id: String) {
        if favoriteChannelIDs.contains(id) {
            favoriteChannelIDs.remove(id)
            haptics.impact(.light)
        } else {
            favoriteChannelIDs.insert(id)
            haptics.impact(.medium)
        }
    }

    func requestAction(_ action: ToolbarAction) {
        pendingAction = action
        showAlertDialog = true
    }

    func confirmAction() {
        guard let action = pendingAction else { return }
        switch action {
        case .clearCache: Task { await clearCache() }
        case .clearFilters: clearAllPreferences()
        case .removeFavorites: removeAllFavorites()
        }
        resetDialog()
    }

    func cancelAction() { resetDialog() }

    private func resetDialog() {
        pendingAction = nil
        showAlertDialog = false
    }

    func setGrouping(_ grouping: Grouping) {
        guard self.grouping != grouping else { return }
        self.grouping = grouping
        storedGroupingRaw = grouping.rawValue
        haptics.selection()
        schedulePreferencesPush()
    }

    func setScope(_ scope: ChannelScope) {
        guard channelScope != scope else { return }
        channelScope = scope
        haptics.selection()
        if scope == .favorites {
            Task { [weak self] in
                await self?.syncCloudState()
            }
        }
    }

    func setSectionSort(_ sortOrder: SortOrder) {
        guard sectionSort != sortOrder else { return }
        sectionSort = sortOrder
        storedSectionSortRaw = sortOrder.rawValue
        haptics.selection()
        schedulePreferencesPush()
    }

    func setChannelSort(_ sortOrder: SortOrder) {
        guard channelSort != sortOrder else { return }
        channelSort = sortOrder
        storedChannelSortRaw = sortOrder.rawValue
        haptics.selection()
        schedulePreferencesPush()
    }

    func setLayout(_ layout: ChannelLayout) {
        guard self.layout != layout else { return }
        self.layout = layout
        storedLayoutRaw = layout.rawValue
        haptics.selection()
        schedulePreferencesPush()
    }

    func syncLayoutFromStorage() {
        let persisted = ChannelLayout(rawValue: storedLayoutRaw) ?? .list
        if layout != persisted { layout = persisted }
    }

    func refreshAccessibilityLayoutState(isAccessibilitySize: Bool) {
        syncLayoutFromStorage()
        enforceListIfAccessibility(isAccessibilitySize)
    }

    func clearAllPreferences() {
        grouping = .name
        storedGroupingRaw = Grouping.name.rawValue
        sectionSort = .ascending
        storedSectionSortRaw = SortOrder.ascending.rawValue
        channelSort = .ascending
        storedChannelSortRaw = SortOrder.ascending.rawValue
        selectedCountries.removeAll()
        selectedCategories.removeAll()
        hideUnavailableStreams = false
        haptics.notification(.warning)
    }

    func removeAllFavorites() {
        favoriteChannelIDs.removeAll()
        haptics.notification(.error)
    }

    func clearCache() async {
        haptics.notification(.warning)
        state = .loading
        channels = []
        groupedResult = []
        try? await manageCache?.clearCache()
        imageCache.clear()
        await load()
    }

    func selectionHaptic() { haptics.selection() }

    func enforceListIfAccessibility(_ isAccessibilitySize: Bool) {
        guard isAccessibilitySize, layout == .grid else { return }
        storedLayoutRaw = ChannelLayout.list.rawValue
        gridAlert = .autoList
        layout = .list
    }

    func handleGridUnavailable() { gridAlert = .gridUnavailable }
    func clearGridAlert() { gridAlert = nil }

    var toolbarAlertTitle: String {
        switch pendingAction {
        case .clearCache: return String(\MyTVStrings.clearCacheAlertTitle)
        case .clearFilters: return String(\MyTVStrings.clearFiltersAlertTitle)
        case .removeFavorites: return String(\MyTVStrings.removeFavoritesAlertTitle)
        case .none: return ""
        }
    }

    var toolbarAlertConfirm: String {
        switch pendingAction {
        case .clearCache: return String(\MyTVStrings.clearCacheConfirm)
        case .clearFilters: return String(\MyTVStrings.clearFiltersConfirm)
        case .removeFavorites: return String(\MyTVStrings.removeFavoritesConfirm)
        case .none: return ""
        }
    }

    var gridAlertTitle: String {
        switch gridAlert {
        case .autoList: return String(\MyTVStrings.layoutAutoListTitle)
        case .gridUnavailable: return String(\MyTVStrings.layoutUnavailableTitle)
        case .none: return ""
        }
    }

    var gridAlertMessage: String {
        switch gridAlert {
        case .autoList: return String(\MyTVStrings.layoutAutoListMessage)
        case .gridUnavailable: return String(\MyTVStrings.layoutUnavailableMessage)
        case .none: return ""
        }
    }

    var gridAlertOk: String {
        switch gridAlert {
        case .autoList: return String(\MyTVStrings.layoutAutoListOk)
        case .gridUnavailable, .none: return String(\MyTVStrings.layoutUnavailableOk)
        }
    }
}

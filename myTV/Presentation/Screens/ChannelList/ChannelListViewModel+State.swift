//
//  ChannelListViewModel+State.swift
//  myTV
//
//  Created by Anurag Chourasia on 23/01/26.
//

import LocalizationKit
import Foundation
import UIComponentsKit

extension ChannelListViewModel {
    var isFilteredEmpty: Bool {
        groupedResult.allSatisfy { $0.1.isEmpty }
    }

    var allCountries: [String] {
        Array(Set(channels.map(\.country))).sorted()
    }

    var allCategories: [String] {
        Array(Set(channels.flatMap(\.categories))).sorted()
    }

    var offlineBannerViewModel: OfflineBannerViewModel { .default }
    var errorViewModel: ErrorViewModel { .generic }
    var navigationTitle: String { String(\MyTVStrings.appName) }
    var cancelButtonTitle: String { String(\CommonStrings.cancel) }
    var channelEmptyTitle: String { String(\MyTVStrings.noChannelsTitle) }
    var channelEmptyMessage: String { String(\MyTVStrings.noChannelsMessage) }
    var noResultsTitle: String { String(\MyTVStrings.noResultsTitle) }
    var noResultsMessage: String { String(\MyTVStrings.noResultsMessage) }
    var sortAndFilterSectionTitle: String { String(\MyTVStrings.sortAndFilterTitle) }
    var groupByMenuTitle: String { String(\MyTVStrings.sectionGroupBy) }
    var sectionSortingTitle: String { String(\MyTVStrings.sectionTitle) }
    var channelSortingTitle: String { String(\MyTVStrings.channelTitle) }
    var sortingMenuTitle: String { String(\MyTVStrings.sectionSorting) }
    var countriesFilterTitle: String { String(\MyTVStrings.countries) }
    var categoriesFilterTitle: String { String(\MyTVStrings.categories) }
    var filterMenuTitle: String { String(\MyTVStrings.sectionFilter) }
    var actionsSectionTitle: String { String(\MyTVStrings.actionsTitle) }
    var clearCacheActionTitle: String { String(\MyTVStrings.clearCacheAction) }
    var clearFiltersActionTitle: String { String(\MyTVStrings.clearFiltersAction) }
    var removeFavoritesActionTitle: String { String(\MyTVStrings.removeFavoritesAction) }
    var layoutSectionTitle: String { String(\MyTVStrings.layoutMenuTitle) }
    var appearanceSectionTitle: String { String(\MyTVStrings.appearanceMenuTitle) }
    var aboutSectionTitle: String { String(\MyTVStrings.aboutMenuTitle) }
    var layoutMenuTitle: String { String(\MyTVStrings.layoutTitle) }

    func title(for layout: ChannelLayout) -> String {
        switch layout {
        case .list: return String(\MyTVStrings.layoutList)
        case .grid: return String(\MyTVStrings.layoutGrid)
        }
    }

    var hasSelectedCountryFilters: Bool { !selectedCountries.isEmpty }
    var hasSelectedCategoryFilters: Bool { !selectedCategories.isEmpty }

    func shouldShowGrid(isAccessibilitySize: Bool) -> Bool {
        layout == .grid && !isAccessibilitySize
    }

    func sectionTitle(for key: String) -> String {
        switch grouping {
        case .country: return CountryDisplay.label(for: key)
        case .category: return CategoryDisplay.label(for: key)
        case .name: return key
        }
    }

    func countryDisplayName(_ value: String) -> String { CountryDisplay.label(for: value) }
    func categoryDisplayName(_ value: String) -> String { CategoryDisplay.label(for: value) }
    func countrySortKey(_ value: String) -> String { CountryDisplay.sortKey(for: value) }
    func categorySortKey(_ value: String) -> String { CategoryDisplay.sortKey(for: value) }
}

extension ChannelGrouping {
    var title: String {
        switch self {
        case .name: return String(\MyTVStrings.groupingName)
        case .country: return String(\MyTVStrings.groupingCountry)
        case .category: return String(\MyTVStrings.groupingCategory)
        }
    }
}

extension ChannelSortOrder {
    var title: String {
        switch self {
        case .ascending: return String(\MyTVStrings.sortAscending)
        case .descending: return String(\MyTVStrings.sortDescending)
        }
    }
}

extension ChannelScope {
    var title: String {
        switch self {
        case .all: return String(\MyTVStrings.allChannels)
        case .favorites: return String(\MyTVStrings.favorites)
        }
    }
}

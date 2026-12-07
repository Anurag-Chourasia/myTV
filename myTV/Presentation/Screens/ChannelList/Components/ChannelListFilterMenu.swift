//
//  ChannelListFilterMenu.swift
//  myTV
//
//  Created by Anurag Chourasia on 26/01/26.
//

import SwiftUI
import DesignTokensKit
import LocalizationKit
import UIComponentsKit

struct ChannelListFilterMenu: View {
    @ObservedObject var viewModel: ChannelListViewModel

    var body: some View {
        Menu {
            Button { viewModel.hideUnavailableStreams.toggle() } label: {
                if viewModel.hideUnavailableStreams {
                    Label(String(\MyTVStrings.channelFilterHideUnavailable), \.checkmark)
                } else {
                    Text(\MyTVStrings.channelFilterHideUnavailable)
                }
            }
            .accessibilityIdentifier(.hideUnavailableStreams)
            Divider()
            NavigationLink {
                MultiSelectView(
                    title: viewModel.countriesFilterTitle,
                    options: viewModel.allCountries,
                    selection: $viewModel.selectedCountries,
                    labelForOption: viewModel.countryDisplayName,
                    sortKeyForOption: viewModel.countrySortKey,
                    haptics: viewModel.haptics
                )
            } label: {
                Label(
                    viewModel.countriesFilterTitle,
                    viewModel.hasSelectedCountryFilters ? \.checkmark : \.globe
                )
            }
            NavigationLink {
                MultiSelectView(
                    title: viewModel.categoriesFilterTitle,
                    options: viewModel.allCategories,
                    selection: $viewModel.selectedCategories,
                    labelForOption: viewModel.categoryDisplayName,
                    sortKeyForOption: viewModel.categorySortKey,
                    haptics: viewModel.haptics
                )
            } label: {
                Label(
                    viewModel.categoriesFilterTitle,
                    viewModel.hasSelectedCategoryFilters ? \.checkmark : \.tag
                )
            }
        } label: {
            Label(viewModel.filterMenuTitle, \.line3HorizontalDecreaseCircle)
        }
    }
}

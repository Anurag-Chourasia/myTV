//
//  ChannelListToolbar.swift
//  myTV
//
//  Created by Anurag Chourasia on 26/01/26.
//

import SwiftUI
import DesignTokensKit
import LocalizationKit
import UIComponentsKit

struct ChannelListToolbar: ToolbarContent {
    @ObservedObject var viewModel: ChannelListViewModel
    @Binding var activeSheet: ChannelListView.ActiveSheet?
    let dynamicTypeSize: DynamicTypeSize

    var body: some ToolbarContent {
        ToolbarItem(placement: .navigationBarTrailing) {
            Menu {
                Section {
                    Button { activeSheet = .userSettings } label: {
                        Label(String(\CommonStrings.authSectionProfile), \.personCropCircle)
                    }
                }
                Divider()
                Section(viewModel.sortAndFilterSectionTitle) {
                    ChannelListSortMenu(viewModel: viewModel)
                    ChannelListFilterMenu(viewModel: viewModel)
                }
                Divider()
                Section(viewModel.actionsSectionTitle) {
                    Button(viewModel.clearCacheActionTitle, role: .destructive) { viewModel.requestAction(.clearCache) }
                    Button(viewModel.clearFiltersActionTitle, role: .destructive) {
                        viewModel.requestAction(.clearFilters)
                    }
                    Button(viewModel.removeFavoritesActionTitle, role: .destructive) {
                        viewModel.requestAction(.removeFavorites)
                    }
                }
                Divider()
                layoutSection
                appearanceSection
                Divider()
                Section {
                    Button { activeSheet = .about } label: {
                        Label(viewModel.aboutSectionTitle, \.infoCircle)
                    }
                }
            } label: {
                Image(\.line3Horizontal)
                    .accessibilityLabel(\.a11yMenuOptions)
                    .accessibilityHint(\.a11yMenuOptionsHint)
            }
        }
    }

    private var layoutSection: some View {
        Section(viewModel.layoutSectionTitle) {
            LayoutSwitchMenu(
                selectedLayout: viewModel.layout,
                onSelectLayout: viewModel.setLayout,
                onGridUnavailable: viewModel.handleGridUnavailable,
                isAccessibilitySize: dynamicTypeSize.isAccessibilitySize,
                menuTitle: viewModel.layoutMenuTitle,
                titleForLayout: viewModel.title(for:)
            )
        }
    }

    private var appearanceSection: some View {
        Section(viewModel.appearanceSectionTitle) {
            AppearanceMenu(
                title: String(\MyTVStrings.appearanceMenuTitle),
                systemTitle: String(\MyTVStrings.appearanceSystem),
                lightTitle: String(\MyTVStrings.appearanceLight),
                darkTitle: String(\MyTVStrings.appearanceDark),
                onSelection: { viewModel.selectionHaptic() }
            )
        }
    }
}

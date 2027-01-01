//
//  ChannelListResultsView.swift
//  myTV
//
//  Created by Anurag Chourasia on 26/01/26.
//

import SwiftUI
import DesignTokensKit
import LocalizationKit

struct ChannelListResultsView: View {
    @ObservedObject var viewModel: ChannelListViewModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let isAccessibilitySize = dynamicTypeSize.isAccessibilitySize
        if viewModel.shouldShowGrid(isAccessibilitySize: isAccessibilitySize) {
            ChannelListGridView(viewModel: viewModel, isAccessibilitySize: isAccessibilitySize)
        } else {
            channelList
        }
    }

    private var channelList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: LayoutPreset.compact.itemSpacing) {
                if !viewModel.recentChannels.isEmpty,
                   viewModel.channelScope == .all,
                   viewModel.debouncedSearchText.isEmpty {
                    RecentlyWatchedCarouselView(
                        title: viewModel.recentSectionTitle,
                        channels: viewModel.recentChannels
                    )
                }
                ForEach(viewModel.groupedResult, id: \.0) { section, channels in
                    ChannelSectionHeader(title: viewModel.sectionTitle(for: section))
                    ForEach(channels) { channel in
                        NavigationLink(value: channel) {
                            ChannelRowView(
                                channel: channel,
                                isFavorite: viewModel.favoriteChannelIDs.contains(channel.id),
                                onFavoriteToggle: { viewModel.toggleFavorite(channel.id) }
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint(\.a11yChannelOpenHint)
                    }
                }
            }
            .padding(.all, LayoutPreset.compact.screenInset)
        }
        .refreshable {
            await viewModel.reload()
        }
    }
}

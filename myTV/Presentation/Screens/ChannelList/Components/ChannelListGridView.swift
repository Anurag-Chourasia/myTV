//
//  ChannelListGridView.swift
//  myTV
//
//  Created by Anurag Chourasia on 26/01/26.
//

import SwiftUI
import DesignTokensKit
import LocalizationKit

struct ChannelListGridView: View {
    @ObservedObject var viewModel: ChannelListViewModel
    let isAccessibilitySize: Bool

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading) {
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
                    LazyVGrid(
                        columns: [.init(.adaptive(minimum: gridMinWidth), spacing: LayoutPreset.compact.itemSpacing)]
                    ) {
                        ForEach(channels) { channel in
                            NavigationLink(value: channel) {
                                ChannelGridView(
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
            }
            .padding(.all, LayoutPreset.compact.screenInset)
        }
        .refreshable {
            await viewModel.reload()
        }
    }

    private var gridMinWidth: CGFloat {
        isAccessibilitySize ? DesignMetric.p160 : DesignMetric.p110
    }
}

//
//  ChannelListContentBody.swift
//  myTV
//
//  Created by Anurag Chourasia on 26/01/26.
//

import SwiftUI
import DesignTokensKit
import LocalizationKit

struct ChannelListContentBody: View {
    @ObservedObject var viewModel: ChannelListViewModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        contentBody
            .task {
                if viewModel.channels.isEmpty {
                    await viewModel.load()
                }
            }
            .onAppear {
                viewModel.refreshAccessibilityLayoutState(isAccessibilitySize: dynamicTypeSize.isAccessibilitySize)
            }
            .onChange(of: dynamicTypeSize) { _ in
                viewModel.refreshAccessibilityLayoutState(isAccessibilitySize: dynamicTypeSize.isAccessibilitySize)
            }
    }

    @ViewBuilder
    private var contentBody: some View {
        switch viewModel.state {
        case .loading:
            SkeletonListView()
        case .error(let message):
            errorState(message: message)
        case .empty:
            ChannelListEmptyStateView(
                isOffline: viewModel.showOfflineBanner,
                title: viewModel.channelEmptyTitle,
                message: viewModel.channelEmptyMessage,
                onRetry: { Task { await viewModel.load() } }
            )
        case .loaded:
            if viewModel.isFilteredEmpty {
                ChannelListFilteredEmptyView(
                    title: viewModel.noResultsTitle,
                    message: viewModel.noResultsMessage,
                    onRefresh: { await viewModel.reload() }
                )
            } else {
                ChannelListResultsView(viewModel: viewModel)
            }
        }
    }

    @ViewBuilder
    private func errorState(message: String) -> some View {
        if viewModel.showOfflineBanner {
            ChannelListOfflineStateView { Task { await viewModel.load() } }
        } else {
            ErrorView(viewModel: viewModel.errorViewModel, message: message) {
                Task { await viewModel.load() }
            }
        }
    }
}

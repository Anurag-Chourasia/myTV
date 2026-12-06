//
//  StreamListContentView.swift
//  myTV
//
//  Created by Anurag Chourasia on 26/01/26.
//

import SwiftUI

struct StreamListContentView: View {
    @ObservedObject var viewModel: StreamListViewModel
    let channelId: String

    var body: some View {
        switch viewModel.state {
        case .loading:
            SkeletonListView()
        case .error(let message):
            StreamListErrorStateView(
                message: message,
                showOfflineBanner: viewModel.showOfflineBanner,
                onRetry: { Task { await viewModel.reload(channelId: channelId) } }
            )
        case .empty:
            StreamListEmptyStateView(
                showOfflineBanner: viewModel.showOfflineBanner,
                title: viewModel.emptyStateTitle,
                message: viewModel.emptyStateMessage,
                onRetry: { Task { await viewModel.reload(channelId: channelId) } }
            )
        case .loaded:
            StreamListRowsView(viewModel: viewModel, channelId: channelId)
        }
    }
}

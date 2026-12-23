//
//  ChannelListStateViews.swift
//  myTV
//
//  Created by Anurag Chourasia on 26/01/26.
//

import SwiftUI
import DesignTokensKit
import LocalizationKit
import UIComponentsKit

struct ChannelListOfflineStateView: View {
    let onRetry: () -> Void

    var body: some View {
        EmptyStateMessageView(
            symbol: \.wifiSlash,
            title: String(\CommonStrings.offline),
            message: String(\CommonStrings.offlineMessage)
        ) {
            Button(String(\CommonStrings.retry), action: onRetry)
        }
        .padding(.all, \.sixteen)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}

struct ChannelListEmptyStateView: View {
    let isOffline: Bool
    let title: String
    let message: String
    let onRetry: () -> Void

    var body: some View {
        if isOffline {
            ChannelListOfflineStateView(onRetry: onRetry)
        } else {
            EmptyStateMessageView(symbol: \.tvSlash, title: title, message: message)
                .padding(.all, \.sixteen)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityElement(children: .combine)
        }
    }
}

struct ChannelListFilteredEmptyView: View {
    let title: String
    let message: String
    var onRefresh: (() async -> Void)?

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                EmptyStateMessageView(symbol: \.magnifyingglass, title: title, message: message)
                    .padding(.all, \.sixteen)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                    .accessibilityElement(children: .combine)
            }
            .refreshable {
                await onRefresh?()
            }
        }
    }
}

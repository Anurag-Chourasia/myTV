//
//  StreamListStateViews.swift
//  myTV
//

import SwiftUI
import DesignTokensKit
import LocalizationKit
import UIComponentsKit

struct StreamListErrorStateView: View {
    let message: String
    let showOfflineBanner: Bool
    let onRetry: () -> Void

    var body: some View {
        if showOfflineBanner {
            StreamListOfflineStateView(onRetry: onRetry)
        } else {
            ErrorView(viewModel: .generic, message: message, retry: onRetry)
        }
    }
}

struct StreamListEmptyStateView: View {
    let showOfflineBanner: Bool
    let title: String
    let message: String
    let onRetry: () -> Void

    var body: some View {
        if showOfflineBanner {
            StreamListOfflineStateView(onRetry: onRetry)
        } else {
            EmptyStateMessageView(
                symbol: \.antennaRadiowavesLeftAndRightSlash,
                title: title,
                message: message
            )
            .padding(.all, \.sixteen)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement(children: .combine)
        }
    }
}

private struct StreamListOfflineStateView: View {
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

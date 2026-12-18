//
//  ChannelListView.swift
//  myTV
//
//  Created by Anurag Chourasia on 23/01/26.
//

import SwiftUI
import DesignTokensKit
import LocalizationKit
import AuthKit
import AuthKitUI
import UIComponentsKit

struct ChannelListView: View {
    enum ActiveSheet: Identifiable {
        case about
        case userSettings
        var id: Int { hashValue }
    }
    @StateObject private var viewModel: ChannelListViewModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    private let user: AuthUser?
    private let sessionManager: SessionManager?
    @State private var activeSheet: ActiveSheet?
    private let makeStreamListViewModel: () -> StreamListViewModel
    private let makeAboutViewModel: () -> AboutViewModel
    init(
        viewModel: ChannelListViewModel, user: AuthUser? = nil, sessionManager: SessionManager? = nil,
        makeStreamListViewModel: @escaping () -> StreamListViewModel = Self.defaultStreamListViewModel,
        makeAboutViewModel: @escaping () -> AboutViewModel = Self.defaultAboutViewModel
    ) {
        _viewModel = StateObject(wrappedValue: viewModel)
        self.user = user
        self.sessionManager = sessionManager
        self.makeStreamListViewModel = makeStreamListViewModel
        self.makeAboutViewModel = makeAboutViewModel
    }
    var body: some View {
        NavigationStack {
            VStack(spacing: \.zero) {
                if viewModel.showOfflineBanner && !viewModel.channels.isEmpty {
                    OfflineBanner(viewModel: viewModel.offlineBannerViewModel)
                }
                ChannelStickyBar(
                    scope: Binding(get: { viewModel.channelScope }, set: { viewModel.setScope($0) })
                )
                ChannelListContentBody(viewModel: viewModel)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(\.background, ignoresSafeAreaEdges: .all)
            .navigationDestination(for: Channel.self) { channel in
                StreamListView(
                    viewModel: makeStreamListViewModel(), channelId: channel.id, channelName: channel.name
                )
            }
            .searchable(text: $viewModel.searchText)
            .navigationTitle(viewModel.navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(BrandPalette.current.background, for: .navigationBar)
            .toolbar {
                ChannelListToolbar(
                    viewModel: viewModel, activeSheet: $activeSheet, dynamicTypeSize: dynamicTypeSize
                )
            }
            .tint(\.action)
            .onChange(of: viewModel.storedAppearanceRaw) { _ in
                viewModel.schedulePreferencesPush()
            }
            .onOpenURL { url in
                if Self.shouldDismissSheet(for: url, hasSessionManager: sessionManager != nil) {
                    activeSheet = nil
                }
            }
            .sheet(item: $activeSheet) { sheet in
                ChannelListSheetView(
                    sheet: sheet, resolvedUser: resolvedUser, sessionManager: sessionManager,
                    navigationTitle: viewModel.navigationTitle, makeAboutViewModel: makeAboutViewModel,
                    activeSheet: $activeSheet
                )
            }
        }
    }
    private var resolvedUser: AuthUser? {
        if case .authenticated(let u) = sessionManager?.state { return u } else { return user }
    }
}

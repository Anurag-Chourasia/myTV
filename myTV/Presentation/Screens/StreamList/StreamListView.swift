//
//  StreamListView.swift
//  myTV
//
//  Created by Anurag Chourasia on 23/01/26.
//

import SwiftUI
import DesignTokensKit
import LocalizationKit
import UIComponentsKit
internal import AVFoundation

struct StreamListView: View {

    @StateObject var viewModel: StreamListViewModel
    let channelId: String
    let channelName: String

    var body: some View {
        ZStack {
            content
            if viewModel.isPreparingPlayback {
                LoadingOverlayView(message: viewModel.loadingViewModel.message)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(\.background, ignoresSafeAreaEdges: .all)
        #if os(iOS)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(BrandPalette.current.background, for: .navigationBar)
        #endif
    }

    private var content: some View {
        VStack(spacing: \.zero) {
            if viewModel.showOfflineBanner && !viewModel.streams.isEmpty {
                OfflineBanner(viewModel: viewModel.offlineBannerViewModel)
            }
            StreamListContentView(viewModel: viewModel, channelId: channelId)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle(channelName)
        .screenTools()
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.loadIfNeeded(channelId: channelId)
        }
        .sheet(
            isPresented: $viewModel.isPresentingPlayer,
            onDismiss: { viewModel.dismissPlayer() }
        ) {
            if let player = viewModel.player {
                NavigationStack {
                    StreamPlayerView(
                        player: player,
                        onPiPStateChanged: { active in
                            viewModel.setPictureInPictureActive(active)
                        },
                        onRestoreFromPiP: {
                            viewModel.restoreFromPictureInPicture()
                        }
                    )
                        .ignoresSafeArea(edges: .bottom)
                        .navigationTitle(channelName)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .navigationBarLeading) {
                                Button { viewModel.dismissPlayer() } label: { Image(\.close) }
                                    .accessibilityLabel(String(\MyTVStrings.streamPlayerClose))
                            }
                        }
                        .onAppear { player.play() }
                }
            }
        }
        .alert(
            viewModel.playbackErrorTitle,
            isPresented: Binding(
                get: { viewModel.isShowingPlaybackError },
                set: { if !$0 { viewModel.clearPlaybackError() } }
            )
        ) {
            Button(viewModel.okButtonTitle, role: .cancel) {}
        } message: {
            Text(viewModel.playbackError ?? "")
        }
    }
}

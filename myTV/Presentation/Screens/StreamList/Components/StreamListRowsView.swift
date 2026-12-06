//
//  StreamListRowsView.swift
//  myTV
//

import SwiftUI
import DesignTokensKit
import LocalizationKit

struct StreamListRowsView: View {
    @ObservedObject var viewModel: StreamListViewModel
    let channelId: String

    var body: some View {
        List(viewModel.streams) { stream in
            Button {
                viewModel.playWithFallback(
                    startingFrom: stream,
                    allStreams: viewModel.streams
                )
            } label: {
                VStack(alignment: .leading, spacing: \.four) {
                    Text(stream.title)
                    if let quality = stream.quality {
                        Text(quality)
                            .font(\.caption)
                            .foregroundColor(\.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isPreparingPlayback)
            .accessibilityHint(\.a11yStreamPlayHint)
            .accessibilityLabel(Text(stream.title))
            .accessibilityValue(Text(stream.quality ?? ""))
            .listRowBackground(EmptyView())
        }
        .scrollContentBackground(.hidden)
        .background(\.background)
        .refreshable {
            await viewModel.reload(channelId: channelId)
        }
    }
}

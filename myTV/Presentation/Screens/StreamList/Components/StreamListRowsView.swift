//
//  StreamListRowsView.swift
//  myTV
//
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
                HStack(spacing: \.eight) {
                    VStack(alignment: .leading, spacing: \.four) {
                        Text(stream.title)
                        if let quality = stream.quality {
                            Text(quality)
                                .font(\.caption)
                                .foregroundColor(\.secondary)
                        }
                    }
                    Spacer()
                    if let status = viewModel.streamHealth[stream.id], let label = status.badgeText {
                        healthBadge(for: status, label: label)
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

    private func badgePrefix(for status: StreamHealthStatus) -> String {
        switch status {
        case .healthy:
            return "● "
        case .degraded:
            return "◐ "
        case .unreachable:
            return "○ "
        case .checking, .unknown:
            return ""
        }
    }

    @ViewBuilder
    private func healthBadge(for status: StreamHealthStatus, label: String) -> some View {
        let text = Text(badgePrefix(for: status) + label)
            .font(\.caption2)
            .padding(.horizontal, \.eight)
            .padding(.vertical, \.four)
            .background(\.surface)
            .clipShape(Capsule())
        switch status {
        case .healthy:
            text.foregroundColor(\.action)
        case .degraded, .checking, .unknown:
            text.foregroundColor(\.secondary)
        case .unreachable:
            text.foregroundColor(\.primary)
        }
    }
}

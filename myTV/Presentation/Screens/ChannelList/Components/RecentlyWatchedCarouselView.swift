import SwiftUI
import DesignTokensKit
import UIComponentsKit

struct RecentlyWatchedCarouselView: View {
    let title: String
    let channels: [Channel]

    var body: some View {
        VStack(alignment: .leading, spacing: \.eight) {
            Text(title)
                .font(\.headline)
                .foregroundColor(\.primary)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: LayoutPreset.compact.itemSpacing) {
                    ForEach(channels) { channel in
                        NavigationLink(value: channel) {
                            VStack(spacing: \.four) {
                                ChannelLogo(
                                    url: channel.logoURL,
                                    height: DesignMetric.p48,
                                    width: DesignMetric.p64
                                )
                                Text(channel.name)
                                    .font(\.caption)
                                    .foregroundColor(\.primary)
                                    .lineLimit(CatalogMetrics.listTitleLines)
                            }
                            .frame(width: DesignMetric.p110)
                            .padding(.all, \.eight)
                            .background(\.surface)
                            .clipShape(RoundedRectangle(cornerRadius: LayoutPreset.compact.card.cornerRadius))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

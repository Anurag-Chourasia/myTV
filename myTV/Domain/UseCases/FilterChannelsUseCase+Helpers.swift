//
//  FilterChannelsUseCase+Helpers.swift
//  myTV
//

import Foundation

extension DefaultFilterChannelsUseCase {
    func filterChannels(
        _ channels: [Channel],
        query: String,
        categories: Set<String>,
        countries: Set<String>,
        scope: ChannelScope,
        favorites: Set<String>,
        hideUnavailableStreams: Bool
    ) -> [Channel] {
        channels.filter {
            (!hideUnavailableStreams || $0.hasStreams != false) &&
            (scope == .all || favorites.contains($0.id)) &&
            (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query)) &&
            (countries.isEmpty || countries.contains($0.country)) &&
            (categories.isEmpty || !Set($0.categories).isDisjoint(with: categories))
        }
    }
}

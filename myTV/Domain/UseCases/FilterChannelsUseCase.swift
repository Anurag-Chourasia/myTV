//
//  FilterChannelsUseCase.swift
//  myTV
//

import Foundation

protocol FilterChannelsUseCase: Sendable {
    func execute(
        channels: [Channel],
        query: String,
        categories: Set<String>,
        countries: Set<String>,
        scope: ChannelScope,
        favorites: Set<String>,
        hideUnavailableStreams: Bool,
        grouping: ChannelGrouping,
        sectionSort: ChannelSortOrder,
        channelSort: ChannelSortOrder
    ) -> [(String, [Channel])]
}

final class DefaultFilterChannelsUseCase: FilterChannelsUseCase {
    init() {}

    func execute(
        channels: [Channel],
        query: String,
        categories: Set<String>,
        countries: Set<String>,
        scope: ChannelScope,
        favorites: Set<String>,
        hideUnavailableStreams: Bool,
        grouping: ChannelGrouping,
        sectionSort: ChannelSortOrder,
        channelSort: ChannelSortOrder
    ) -> [(String, [Channel])] {
        let filtered = filterChannels(
            channels, query: query, categories: categories,
            countries: countries, scope: scope,
            favorites: favorites, hideUnavailableStreams: hideUnavailableStreams
        )
        let dict = groupChannels(filtered, grouping: grouping)
        return sortGroupedChannels(dict, grouping: grouping, sectionSort: sectionSort, channelSort: channelSort)
    }
}

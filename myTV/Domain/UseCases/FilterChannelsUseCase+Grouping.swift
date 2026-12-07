import Foundation

extension DefaultFilterChannelsUseCase {
    func groupChannels(_ channels: [Channel], grouping: ChannelGrouping) -> [String: [Channel]] {
        switch grouping {
        case .name:
            return Dictionary(grouping: channels) { channel in
                let clean = channel.name.trimmingCharacters(in: .whitespacesAndNewlines)
                return (clean.first?.isLetter == true) ? String(clean.first!).uppercased() : "#"
            }
        case .country:
            return Dictionary(grouping: channels) { $0.country }
        case .category:
            var dict: [String: [Channel]] = [:]
            for channel in channels {
                for category in channel.categories { dict[category, default: []].append(channel) }
            }
            return dict
        }
    }

    func sortGroupedChannels(
        _ dict: [String: [Channel]],
        grouping: ChannelGrouping,
        sectionSort: ChannelSortOrder,
        channelSort: ChannelSortOrder
    ) -> [(String, [Channel])] {
        let displayKey: (String) -> String = { key in
            switch grouping {
            case .country: return CountryDisplay.sortKey(for: key)
            case .category: return CategoryDisplay.sortKey(for: key)
            case .name: return key == "#" ? (sectionSort == .ascending ? "zzz" : "") : key
            }
        }
        let sortedKeys = dict.keys.sorted {
            sectionSort == .ascending ? displayKey($0) < displayKey($1) : displayKey($0) > displayKey($1)
        }
        return sortedKeys.map { ($0, sortChannels(dict[$0] ?? [], order: channelSort)) }
    }

    private func sortChannels(_ channels: [Channel], order: ChannelSortOrder) -> [Channel] {
        let cmp: (Channel, Channel) -> Bool = { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return order == .ascending ? channels.sorted(by: cmp) : channels.sorted { cmp($1, $0) }
    }
}

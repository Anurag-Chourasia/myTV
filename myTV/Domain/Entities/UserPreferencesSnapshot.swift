import Foundation

struct UserPreferencesSnapshot: Codable, Equatable, Sendable {
    var recentChannelIds: [String]
    var grouping: String
    var sectionSort: String
    var channelSort: String
    var layout: String
    var appearance: String
    var selectedCountries: [String]
    var selectedCategories: [String]
    var hideUnavailableStreams: Bool

    enum CodingKeys: String, CodingKey {
        case recentChannelIds = "recent_channel_ids"
        case grouping
        case sectionSort = "section_sort"
        case channelSort = "channel_sort"
        case layout
        case appearance
        case selectedCountries = "selected_countries"
        case selectedCategories = "selected_categories"
        case hideUnavailableStreams = "hide_unavailable_streams"
    }
}

protocol UserPreferencesSyncing: Sendable {
    func pull() async -> UserPreferencesSnapshot?
    @discardableResult
    func push(_ snapshot: UserPreferencesSnapshot) async -> Bool
}

struct NoopUserPreferencesSync: UserPreferencesSyncing {
    func pull() async -> UserPreferencesSnapshot? { nil }
    func push(_ snapshot: UserPreferencesSnapshot) async -> Bool { false }
}

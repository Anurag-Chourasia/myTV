import Foundation

struct RecentChannelStore: RecentChannelStoring {
    static let maxCount = 10
    private static let lock = NSLock()
    private let defaults: UserDefaults
    private let ownerID: String?
    private let key = "recentChannelIDs.owners.v1"

    init(defaults: UserDefaults = .standard, ownerID: UUID? = nil) {
        self.defaults = defaults
        self.ownerID = ownerID?.uuidString.lowercased()
    }

    func load() -> [String] {
        Self.lock.lock()
        defer { Self.lock.unlock() }
        guard let state = defaults.object(forKey: key) as? [String: [String]] else {
            return []
        }
        return Array((state[ownerID ?? "guest"] ?? []).prefix(Self.maxCount))
    }

    func save(_ ids: [String]) {
        Self.lock.lock()
        defer { Self.lock.unlock() }
        var state = (defaults.object(forKey: key) as? [String: [String]]) ?? [:]
        state[ownerID ?? "guest"] = Array(ids.prefix(Self.maxCount))
        defaults.set(state, forKey: key)
    }

    static func record(_ channelID: String, into existing: [String]) -> [String] {
        var updated = existing.filter { $0 != channelID }
        updated.insert(channelID, at: 0)
        return Array(updated.prefix(maxCount))
    }
}

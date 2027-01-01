import Foundation

protocol RecentChannelStoring: Sendable {
    func load() -> [String]
    func save(_ ids: [String])
}

final class InMemoryRecentChannelStore: RecentChannelStoring, @unchecked Sendable {
    private var ids: [String]
    private let lock = NSLock()

    init(ids: [String] = []) {
        self.ids = Array(ids.prefix(10))
    }

    func load() -> [String] {
        lock.lock()
        defer { lock.unlock() }
        return ids
    }

    func save(_ ids: [String]) {
        lock.lock()
        defer { lock.unlock() }
        self.ids = Array(ids.prefix(10))
    }
}

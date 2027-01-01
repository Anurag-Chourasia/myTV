import Foundation

enum StreamHealthStatus: Equatable, Sendable {
    case unknown
    case checking
    case healthy(latencyMs: Int)
    case degraded(latencyMs: Int)
    case unreachable

    var badgeText: String? {
        switch self {
        case .unknown:
            return nil
        case .checking:
            return "Checking"
        case .healthy(let latencyMs):
            return "\(latencyMs) ms"
        case .degraded(let latencyMs):
            return "Slow \(latencyMs) ms"
        case .unreachable:
            return "Offline"
        }
    }
}

protocol StreamHealthChecking: Sendable {
    func checkHealth(for url: URL) async -> StreamHealthStatus
}

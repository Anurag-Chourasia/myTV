internal import AVFoundation
import Foundation

actor URLSessionStreamHealthChecker: StreamHealthChecking {
    private struct CachedResult {
        let status: StreamHealthStatus
        let recordedAt: Date
    }

    private let session: URLSession
    private let cacheTTL: TimeInterval
    private let degradedThresholdMs: Int
    private var cache: [URL: CachedResult] = [:]

    init(
        session: URLSession = .shared,
        cacheTTL: TimeInterval = 60,
        degradedThresholdMs: Int = 800
    ) {
        self.session = session
        self.cacheTTL = cacheTTL
        self.degradedThresholdMs = degradedThresholdMs
    }

    func checkHealth(for url: URL) async -> StreamHealthStatus {
        let now = Date()
        if let cached = cache[url], now.timeIntervalSince(cached.recordedAt) < cacheTTL {
            return cached.status
        }

        let start = ContinuousClock.now
        let status = await probe(url: url, startedAt: start)
        cache[url] = CachedResult(status: status, recordedAt: Date())
        return status
    }

    private func probe(url: URL, startedAt: ContinuousClock.Instant) async -> StreamHealthStatus {
        guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else {
            return .unreachable
        }

        if let headStatus = await sendRequest(url: url, method: "HEAD"),
           (200..<400).contains(headStatus) {
            return classify(duration: startedAt.duration(to: .now))
        }

        let getStart = ContinuousClock.now
        let getStatus = await sendRequest(url: url, method: "GET")
        if let getStatus, (200..<400).contains(getStatus) {
            return classify(duration: getStart.duration(to: .now))
        }

        // Only if the server actually responded over HTTP (e.g. 403/405 CDN guard) check AVURLAsset.
        if let getStatus, getStatus == 403 || getStatus == 405 {
            let assetStart = ContinuousClock.now
            if (try? await AVURLAsset(url: url).load(.isPlayable)) == true {
                return classify(duration: assetStart.duration(to: .now))
            }
        }

        return .unreachable
    }

    private func sendRequest(url: URL, method: String) async -> Int? {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 5.0
        request.setValue(
            "AppleCoreMedia/1.0.0.22A3354 (iPhone; U; CPU OS 18_0 like Mac OS X; en_us)",
            forHTTPHeaderField: "User-Agent"
        )
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        do {
            let (bytes, response) = try await session.bytes(for: request)
            bytes.task.cancel()
            return (response as? HTTPURLResponse)?.statusCode
        } catch {
            return nil
        }
    }

    private func classify(duration: Duration) -> StreamHealthStatus {
        let ms = max(
            1,
            Int(duration.components.seconds * 1_000)
                + Int(duration.components.attoseconds / 1_000_000_000_000_000)
        )
        return ms >= degradedThresholdMs ? .degraded(latencyMs: ms) : .healthy(latencyMs: ms)
    }
}

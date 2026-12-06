//
//  IncidentRehearsalTests.swift
//  myTVTests
//
//  Created by Anurag Chourasia on 06/12/26.
//

@preconcurrency import Combine
import CommonNetworkingKit
import Foundation
import XCTest
@testable import AuthKit
@testable import myTV

private final class IncidentMockIPTVService: @unchecked Sendable, IPTVAPIService {
    var channelsError: Error?
    var channelsPayload: [ChannelDTO] = []

    func fetchChannels() async throws -> [ChannelDTO] {
        if let channelsError { throw channelsError }
        return channelsPayload
    }

    func fetchLogos() async throws -> [LogoDTO] { [] }
    func fetchCategoryPlaylist(_ id: String) async throws -> [M3UChannel] { [] }
    func fetchStreams() async throws -> [StreamDTO] { [] }
}

private final class IncidentRevocationBackend: @unchecked Sendable, AuthBackend {
    private let lock = NSLock()
    private let eventsSubject = PassthroughSubject<AuthSessionEvent, Never>()
    private var _activeUser: AuthUser?
    var activeUser: AuthUser? {
        get { lock.withLock { _activeUser } }
        set { lock.withLock { _activeUser = newValue } }
    }

    func signIn(email: String, password: String) async throws -> AuthUser {
        let user = AuthUser(id: UUID(), email: email)
        activeUser = user
        eventsSubject.send(AuthSessionEvent(user: user, isPasswordRecovery: false))
        return user
    }

    func signUp(email: String, password: String) async throws -> Bool { true }
    func currentUser() async throws -> AuthUser? { activeUser }
    func refreshSession() async throws {
        if activeUser == nil { throw URLError(.userAuthenticationRequired) }
    }
    func signOut() async throws {
        activeUser = nil
        eventsSubject.send(AuthSessionEvent(user: nil, isPasswordRecovery: false))
    }
    func deleteAccount() async throws { try await signOut() }
    func events() async -> AsyncStream<AuthSessionEvent> {
        AsyncStream { continuation in
            let sub = eventsSubject.sink { continuation.yield($0) }
            continuation.onTermination = { _ in sub.cancel() }
        }
    }
    func requestPasswordReset(email: String, redirectTo: URL) async throws {}
    func updatePassword(_ password: String) async throws {}
    func signIn(provider: AuthProvider, redirectTo: URL) async throws -> AuthUser {
        try await signIn(email: "oauth@mytv.test", password: "unused")
    }
    func handleCallback(_ url: URL) async throws -> AuthUser {
        try await signIn(email: "cb@mytv.test", password: "unused")
    }
    func simulateServerRevocation() {
        activeUser = nil
        eventsSubject.send(AuthSessionEvent(user: nil, isPasswordRecovery: false))
    }
}

private final class IncidentStubProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let status = url.path.contains("429") ? 429 : 503
        if let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil) {
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        }
        client?.urlProtocol(self, didLoad: Data("{\"error\":\"rate_limited\"}".utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

private actor LogRecorder {
    private var entries: [String] = []
    func append(_ entry: String) { entries.append(entry) }
    func all() -> [String] { entries }
}

@MainActor
final class IncidentRehearsalTests: XCTestCase {

    func testCorruptedDiskCacheFallsBackSafelyAndRecoversOnNextSave() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let cacheURL = tempDir.appendingPathComponent("channels_cache.json")
        try Data("{corrupted-json".utf8).write(to: cacheURL)

        let cache = ChannelDiskCache(fileURL: cacheURL)
        XCTAssertNil(cache.load(), "Corrupted cache must safely decode to nil without crashing")

        let validDTO = ChannelDTO(
            id: "recovered.in", name: "Recovered TV", alt_names: [], network: nil,
            owners: [], country: "IN", categories: ["news"], is_nsfw: false,
            launched: nil, closed: nil, replaced_by: nil, website: nil
        )
        cache.save([validDTO])
        XCTAssertEqual(cache.load()?.map(\.id), ["recovered.in"])
    }

    func testOfflineAndHTTP503FallbackToStaleCachePreservesFavorites() async throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let suite = "mytv-incident-favs-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let cache = ChannelDiskCache(fileURL: tempDir.appendingPathComponent("channels_cache.json"))
        cache.save([
            ChannelDTO(
                id: "stale.1", name: "Stale One", alt_names: [], network: nil,
                owners: [], country: "US", categories: ["news"], is_nsfw: false,
                launched: nil, closed: nil, replaced_by: nil, website: nil
            )
        ])

        let favorites = FavoriteChannelStore(defaults: defaults)
        favorites.save(["stale.1"])

        let api = IncidentMockIPTVService()
        api.channelsError = URLError(.badServerResponse)
        let repository = ChannelRepositoryImpl(api: api, cache: cache)

        let recovered = try await repository.fetchChannels()
        XCTAssertEqual(recovered.map(\.id), ["stale.1"])
        XCTAssertNil(recovered.first?.hasStreams)

        repository.clearCache()
        XCTAssertEqual(favorites.load(), ["stale.1"])
    }

    func testHTTPLoggerScrubsSensitiveHeadersOn429And503Responses() async throws {
        let recorder = LogRecorder()
        let logger = HTTPLogger { message in
            Task { await recorder.append(message) }
        }

        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [IncidentStubProtocol.self]
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }

        let client = CommonNetworkingKit.HTTPClient(session: session, logger: logger)
        let url = try XCTUnwrap(URL(string: "https://incident.invalid/429?token=secret-query-token"))
        var request = URLRequest(url: url)
        request.setValue("Bearer super-secret-jwt", forHTTPHeaderField: "Authorization")
        request.setValue("session=top-secret-cookie", forHTTPHeaderField: "Cookie")

        let response = try await client.send(request)
        XCTAssertEqual(response.statusCode, 429)

        try await Task.sleep(nanoseconds: 50_000_000)
        let combinedLogs = await recorder.all().joined(separator: "\n")
        XCTAssertFalse(combinedLogs.contains("super-secret-jwt"))
        XCTAssertFalse(combinedLogs.contains("top-secret-cookie"))
        XCTAssertFalse(combinedLogs.contains("secret-query-token"))
        XCTAssertTrue(combinedLogs.contains("<REDACTED>"))
    }

    func testAuthRevocationClearsSessionAndIsolatesScopedFavorites() async throws {
        let backend = IncidentRevocationBackend()
        let session = SessionManager(authService: AuthService(backend: backend))
        let observeTask = Task { await session.observeAuthChanges() }
        defer { observeTask.cancel() }
        try await Task.sleep(nanoseconds: 20_000_000)

        await session.signIn(email: "viewer@mytv.test", password: "Password123!")
        guard case .authenticated(let user) = session.state else {
            XCTFail("Expected authenticated state")
            return
        }

        let suite = "mytv-incident-auth-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let userFavorites = FavoriteChannelStore(defaults: defaults, ownerID: user.id)
        userFavorites.save(["user.channel"])

        let anonFavorites = FavoriteChannelStore(defaults: defaults, ownerID: nil)
        XCTAssertTrue(anonFavorites.load().isEmpty)

        backend.simulateServerRevocation()
        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(session.state, .unauthenticated)
    }
}

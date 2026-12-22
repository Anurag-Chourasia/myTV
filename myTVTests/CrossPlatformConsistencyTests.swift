import XCTest
@testable import myTV
#if targetEnvironment(macCatalyst)
import AuthKit
#endif

@MainActor
final class CrossPlatformConsistencyTests: XCTestCase {
    func testChannelListUIFlowFavoritesRecentsAndFilteringConsistency() async throws {
        let suite = "myTV.CrossPlatform.Unit.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let favorites = FavoriteChannelStore(defaults: defaults)
        let recents = RecentChannelStore(defaults: defaults)
        let vm = ChannelListViewModel(
            fetchChannels: DefaultFetchChannelsUseCase(repository: DeveloperStubRepository(scenario: "success")),
            reachability: ReachabilityServiceImpl(),
            haptics: HapticServiceImpl(),
            favorites: favorites,
            recentStore: recents
        )

        await vm.load()
        XCTAssertFalse(vm.channels.isEmpty)

        let first = try XCTUnwrap(vm.channels.first)
        vm.toggleFavorite(first.id)
        XCTAssertTrue(vm.favoriteChannelIDs.contains(first.id))

        vm.recordRecentChannel(first.id)
        XCTAssertEqual(vm.recentChannelIDs.first, first.id)

        vm.channelScope = .favorites
        XCTAssertEqual(vm.channelScope, .favorites)
    }

    #if targetEnvironment(macCatalyst)
    func testMacCatalystOAuthAuthorizeURLConstruction() throws {
        let backend = MacCatalystOAuthAuthBackend(inner: DummyMyTVAuthBackend())
        let redirect = try XCTUnwrap(URL(string: "mytv-auth://callback"))
        let url = try XCTUnwrap(backend.authorizeURL(for: .google, redirectTo: redirect))
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        XCTAssertTrue(components.path.hasSuffix("/auth/v1/authorize"))
        XCTAssertEqual(components.queryItems?.first(where: { $0.name == "provider" })?.value, "google")
        XCTAssertEqual(
            components.queryItems?.first(where: { $0.name == "redirect_to" })?.value,
            redirect.absoluteString
        )
    }
    #endif
}

#if targetEnvironment(macCatalyst)
private final class DummyMyTVAuthBackend: AuthBackend, @unchecked Sendable {
    func signIn(email: String, password: String) async throws -> AuthUser { throw CancellationError() }
    func signUp(email: String, password: String) async throws -> Bool { false }
    func currentUser() async throws -> AuthUser? { nil }
    func refreshSession() async throws {}
    func events() async -> AsyncStream<AuthSessionEvent> { AsyncStream { $0.finish() } }
    func requestPasswordReset(email: String, redirectTo: URL) async throws {}
    func requestPasswordReset(email: String) async throws {}
    func updatePassword(_ password: String) async throws {}
    func signIn(provider: AuthProvider, redirectTo: URL) async throws -> AuthUser { throw CancellationError() }
    func handleCallback(_ url: URL) async throws -> AuthUser { throw CancellationError() }
    func signOut() async throws {}
    func deleteAccount() async throws {}
    func updateProfile(email: String?, firstName: String?, lastName: String?, phone: String?) async throws -> AuthUser {
        throw CancellationError()
    }
    func updateProfile(firstName: String?, lastName: String?, phone: String?) async throws -> AuthUser {
        throw CancellationError()
    }
    func sendPasswordResetOTP(email: String?, phone: String?) async throws {}
    func verifyPasswordResetOTP(email: String?, phone: String?, token: String) async throws {}
    func changePassword(currentPassword: String, newPassword: String, otpCode: String) async throws {}
    func changePassword(currentPassword: String, newPassword: String) async throws {}
    func verifyCurrentPassword(_ password: String) async throws {}
    func signOutGlobal() async throws {}
    func signOutOthers() async throws {}
    func signInWithSSOTicket(_ ticket: SSOHandoffTicket) async throws -> AuthUser { throw CancellationError() }
    func currentSessionSnapshot() async throws -> AuthSessionSnapshot? { nil }
    func validateSession() async throws -> AuthUser? { nil }
}
#endif

import XCTest
import SwiftUI
@testable import AuthKit
@testable import myTV

@MainActor
final class CrossAppSSORoutingTests: XCTestCase {

    private func makeConfiguration() throws -> AppAuthConfiguration {
        let projectURL = try XCTUnwrap(URL(string: "https://example.supabase.co"))
        let callbackURL = try XCTUnwrap(URL(string: "mytv-auth://auth/callback"))
        return AppAuthConfiguration(
            projectURL: projectURL,
            publishableKey: "sb_publishable_test",
            callbackURL: callbackURL,
            storageKey: "com.anurag.myTV.test.session",
            providers: [.google, .github],
            environment: .production,
            appID: .myTV,
            ssoAccessGroup: "M4HZKMDG75.com.anurag.ecosystem.sso"
        )
    }

    func testBundleConfigurationInfersMyTVAppIDAndSSOAccessGroup() throws {
        let config = try XCTUnwrap(AppAuthConfiguration.fromBundle())
        XCTAssertEqual(config.appID, .myTV)
        XCTAssertEqual(config.ssoAccessGroup, "M4HZKMDG75.com.anurag.ecosystem.sso")

        let queries = Bundle.main.object(forInfoDictionaryKey: "LSApplicationQueriesSchemes") as? [String] ?? []
        XCTAssertTrue(queries.contains("motivationdaily"))
        XCTAssertTrue(queries.contains("showbook"))

        let urlTypes = Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]] ?? []
        let schemes = urlTypes.flatMap { $0["CFBundleURLSchemes"] as? [String] ?? [] }
        XCTAssertTrue(schemes.contains("mytv-auth"))
        XCTAssertTrue(schemes.contains("mytv"))
    }

    func testRoutesAuthAndSSOCallbacksWhenEnabledAndIgnoresWhenDisabled() throws {
        let config = try makeConfiguration()
        let router = AppDeepLinkRouter(configuration: config)

        let authCallback = try XCTUnwrap(URL(string: "mytv-auth://auth/callback?code=pkce-123"))
        XCTAssertEqual(router.route(authCallback, isAuthenticationEnabled: true), .callback(authCallback))
        XCTAssertEqual(router.route(authCallback, isAuthenticationEnabled: false), .ignored)

        let ssoCallback = try XCTUnwrap(URL(string: "mytv-auth://sso/callback?nonce=n1&state=s1&source=showbook"))
        XCTAssertEqual(router.route(ssoCallback, isAuthenticationEnabled: true), .callback(ssoCallback))
        XCTAssertEqual(router.route(ssoCallback, isAuthenticationEnabled: false), .ignored)

        let wrongSchemeCallback = try XCTUnwrap(URL(string: "showbook-auth://sso/callback?nonce=n1&state=s1"))
        XCTAssertEqual(router.route(wrongSchemeCallback, isAuthenticationEnabled: true), .ignored)
    }

    func testRoutesIncomingSSOAuthorizeRequestWhenEnabledOrBouncesUnavailable() throws {
        let config = try makeConfiguration()
        let router = AppDeepLinkRouter(configuration: config)
        let authorizeURL = try XCTUnwrap(
            URL(string: "mytv://sso/authorize?caller=showbook&callback=showbook-auth://sso/callback&nonce=n1&state=s1")
        )

        XCTAssertEqual(router.route(authorizeURL, isAuthenticationEnabled: true), .ssoRequest(authorizeURL))

        let disabledRoute = router.route(authorizeURL, isAuthenticationEnabled: false)
        guard case .openExternal(let bounceURL) = disabledRoute else {
            return XCTFail("Expected .openExternal bounce when authentication is disabled, got \(disabledRoute)")
        }
        let components = try XCTUnwrap(URLComponents(url: bounceURL, resolvingAgainstBaseURL: false))
        XCTAssertEqual(components.scheme, "showbook-auth")
        XCTAssertEqual(components.host, "sso")
        XCTAssertEqual(components.path, "/callback")
        let query = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).compactMap { item in
            item.value.map { (item.name, $0) }
        })
        XCTAssertEqual(query["error"], "unavailable")
        XCTAssertEqual(query["state"], "s1")
        XCTAssertEqual(query["source"], "mytv")

        let unconfiguredRouter = AppDeepLinkRouter(configuration: nil, appID: .myTV)
        guard case .openExternal(let unconfiguredBounce) = unconfiguredRouter.route(
            authorizeURL,
            isAuthenticationEnabled: true
        ) else {
            return XCTFail("Expected .openExternal bounce when configuration is nil")
        }
        XCTAssertTrue(unconfiguredBounce.absoluteString.contains("error=unavailable"))
    }

    func testRejectsInvalidIncomingSSORequests() throws {
        let config = try makeConfiguration()
        let router = AppDeepLinkRouter(configuration: config)

        let invalidURLs = [
            "mytv://sso/authorize?caller=evil&callback=evil-auth://sso/callback&nonce=n1&state=s1",
            "mytv://sso/authorize?caller=mytv&callback=mytv-auth://sso/callback&nonce=n1&state=s1",
            "mytv://sso/authorize?caller=showbook&callback=motivationdaily-auth://sso/callback&nonce=n1&state=s1",
            "mytv://sso/authorize?caller=showbook&callback=https://attacker.example/callback&nonce=n1&state=s1",
            "mytv://sso/authorize?caller=showbook&callback=showbook-auth://sso/callback?extra=1&nonce=n1&state=s1",
            "mytv://sso/authorize?caller=showbook&callback=showbook-auth://user@sso/callback&nonce=n1&state=s1",
            "mytv://sso/authorize?caller=showbook&callback=showbook-auth://user:pass@sso/callback&nonce=n1&state=s1",
            "mytv://sso/authorize?caller=showbook&callback=showbook-auth://sso:8080/callback&nonce=n1&state=s1",
            "mytv://sso/authorize?caller=showbook&callback=showbook-auth://sso/callback&nonce=&state=s1",
            "mytv://sso/authorize?caller=showbook&callback=showbook-auth://sso/callback&nonce=n1",
            "showbook://sso/authorize?caller=motivationdaily&callback=motivationdaily-auth://sso/callback&nonce=n1&state=s1",
            "mytv://sso/unknown?caller=showbook&callback=showbook-auth://sso/callback&nonce=n1&state=s1"
        ]

        for raw in invalidURLs {
            let url = try XCTUnwrap(URL(string: raw))
            XCTAssertEqual(
                router.route(url, isAuthenticationEnabled: true),
                .ignored,
                "Expected \(raw) to be ignored when auth is enabled"
            )
            XCTAssertEqual(
                router.route(url, isAuthenticationEnabled: false),
                .ignored,
                "Expected \(raw) to be ignored when auth is disabled"
            )
        }
    }

    func testHandleUpdatesLaunchSettingsAndBindingsCorrectly() throws {
        let config = try makeConfiguration()
        let router = AppDeepLinkRouter(configuration: config)
        let ssoRequest = try XCTUnwrap(
            URL(string: "mytv://sso/authorize?caller=motivationdaily&callback=motivationdaily-auth://sso/callback&nonce=n2&state=s2")
        )
        let ssoCallback = try XCTUnwrap(
            URL(string: "mytv-auth://sso/callback?nonce=n3&state=s3&source=showbook")
        )

        var showingLaunch = true
        var authEnabled = false
        var pendingCallback: URL?
        var pendingSSO: URL?
        var openedExternal: [URL] = []

        // 1. Launch settings visible & runtime auth disabled -> bounce unavailable, stay on launch settings
        AppDeepLinkRouter.handle(
            ssoRequest,
            showingLaunchSettings: Binding(get: { showingLaunch }, set: { showingLaunch = $0 }),
            runtimeAuthenticationEnabled: false,
            authenticationEnabled: Binding(get: { authEnabled }, set: { authEnabled = $0 }),
            pendingCallbackURL: Binding(get: { pendingCallback }, set: { pendingCallback = $0 }),
            pendingSSORequestURL: Binding(get: { pendingSSO }, set: { pendingSSO = $0 }),
            openURL: { openedExternal.append($0) },
            router: router
        )
        XCTAssertTrue(showingLaunch)
        XCTAssertFalse(authEnabled)
        XCTAssertNil(pendingSSO)
        XCTAssertEqual(openedExternal.count, 1)
        XCTAssertTrue(openedExternal[0].absoluteString.hasPrefix("motivationdaily-auth://sso/callback?"))
        XCTAssertTrue(openedExternal[0].absoluteString.contains("error=unavailable"))

        // 2. Launch settings visible & runtime auth enabled -> dismiss launch settings and forward SSO request
        openedExternal.removeAll()
        AppDeepLinkRouter.handle(
            ssoRequest,
            showingLaunchSettings: Binding(get: { showingLaunch }, set: { showingLaunch = $0 }),
            runtimeAuthenticationEnabled: true,
            authenticationEnabled: Binding(get: { authEnabled }, set: { authEnabled = $0 }),
            pendingCallbackURL: Binding(get: { pendingCallback }, set: { pendingCallback = $0 }),
            pendingSSORequestURL: Binding(get: { pendingSSO }, set: { pendingSSO = $0 }),
            openURL: { openedExternal.append($0) },
            router: router
        )
        XCTAssertFalse(showingLaunch)
        XCTAssertTrue(authEnabled)
        XCTAssertEqual(pendingSSO, ssoRequest)
        XCTAssertTrue(openedExternal.isEmpty)

        // 3. Launch settings dismissed & auth enabled (AppAuthGate already mounted) -> do not re-queue bindings
        pendingSSO = nil
        pendingCallback = nil
        AppDeepLinkRouter.handle(
            ssoCallback,
            showingLaunchSettings: Binding(get: { showingLaunch }, set: { showingLaunch = $0 }),
            runtimeAuthenticationEnabled: true,
            authenticationEnabled: Binding(get: { authEnabled }, set: { authEnabled = $0 }),
            pendingCallbackURL: Binding(get: { pendingCallback }, set: { pendingCallback = $0 }),
            pendingSSORequestURL: Binding(get: { pendingSSO }, set: { pendingSSO = $0 }),
            openURL: { openedExternal.append($0) },
            router: router
        )
        XCTAssertNil(pendingCallback)
        XCTAssertNil(pendingSSO)
        XCTAssertTrue(openedExternal.isEmpty)

        AppDeepLinkRouter.handle(
            ssoRequest,
            showingLaunchSettings: Binding(get: { showingLaunch }, set: { showingLaunch = $0 }),
            runtimeAuthenticationEnabled: true,
            authenticationEnabled: Binding(get: { authEnabled }, set: { authEnabled = $0 }),
            pendingCallbackURL: Binding(get: { pendingCallback }, set: { pendingCallback = $0 }),
            pendingSSORequestURL: Binding(get: { pendingSSO }, set: { pendingSSO = $0 }),
            openURL: { openedExternal.append($0) },
            router: router
        )
        XCTAssertNil(pendingCallback)
        XCTAssertNil(pendingSSO)
        XCTAssertTrue(openedExternal.isEmpty)

        // 4. Launch settings visible & runtime auth enabled (even when authEnabled was pre-set) -> dismisses & queues callback
        showingLaunch = true
        AppDeepLinkRouter.handle(
            ssoCallback,
            showingLaunchSettings: Binding(get: { showingLaunch }, set: { showingLaunch = $0 }),
            runtimeAuthenticationEnabled: true,
            authenticationEnabled: Binding(get: { authEnabled }, set: { authEnabled = $0 }),
            pendingCallbackURL: Binding(get: { pendingCallback }, set: { pendingCallback = $0 }),
            pendingSSORequestURL: Binding(get: { pendingSSO }, set: { pendingSSO = $0 }),
            openURL: { openedExternal.append($0) },
            router: router
        )
        XCTAssertFalse(showingLaunch)
        XCTAssertEqual(pendingCallback, ssoCallback)
        XCTAssertTrue(openedExternal.isEmpty)

        // 5. Release / launch settings hidden & auth disabled -> bounce unavailable immediately
        authEnabled = false
        pendingCallback = nil
        AppDeepLinkRouter.handle(
            ssoRequest,
            showingLaunchSettings: .constant(false),
            runtimeAuthenticationEnabled: false,
            authenticationEnabled: Binding(get: { authEnabled }, set: { authEnabled = $0 }),
            pendingCallbackURL: Binding(get: { pendingCallback }, set: { pendingCallback = $0 }),
            pendingSSORequestURL: Binding(get: { pendingSSO }, set: { pendingSSO = $0 }),
            openURL: { openedExternal.append($0) },
            router: router
        )
        XCTAssertNil(pendingSSO)
        XCTAssertEqual(openedExternal.count, 1)
    }

    func testDismissesShowcaseSettingsSheetWhenAuthGateMountedOnSSOOrCallback() throws {
        let config = try makeConfiguration()
        let router = AppDeepLinkRouter(configuration: config)
        let ssoRequest = try XCTUnwrap(
            URL(string: "mytv://sso/authorize?caller=showbook&callback=showbook-auth://sso/callback&nonce=n4&state=s4")
        )
        let ssoCallback = try XCTUnwrap(
            URL(string: "mytv-auth://sso/callback?nonce=n5&state=s5&source=showbook")
        )

        var showingLaunch = false
        var showingSettingsSheet = true
        var authEnabled = true
        var pendingCallback: URL?
        var pendingSSO: URL?
        var openedExternal: [URL] = []

        AppDeepLinkRouter.handle(
            ssoRequest,
            showingLaunchSettings: Binding(get: { showingLaunch }, set: { showingLaunch = $0 }),
            showingSettingsSheet: Binding(get: { showingSettingsSheet }, set: { showingSettingsSheet = $0 }),
            runtimeAuthenticationEnabled: true,
            authenticationEnabled: Binding(get: { authEnabled }, set: { authEnabled = $0 }),
            pendingCallbackURL: Binding(get: { pendingCallback }, set: { pendingCallback = $0 }),
            pendingSSORequestURL: Binding(get: { pendingSSO }, set: { pendingSSO = $0 }),
            openURL: { openedExternal.append($0) },
            router: router
        )
        XCTAssertFalse(showingSettingsSheet)
        XCTAssertNil(pendingCallback)
        XCTAssertNil(pendingSSO)
        XCTAssertTrue(openedExternal.isEmpty)

        showingSettingsSheet = true
        AppDeepLinkRouter.handle(
            ssoCallback,
            showingLaunchSettings: Binding(get: { showingLaunch }, set: { showingLaunch = $0 }),
            showingSettingsSheet: Binding(get: { showingSettingsSheet }, set: { showingSettingsSheet = $0 }),
            runtimeAuthenticationEnabled: true,
            authenticationEnabled: Binding(get: { authEnabled }, set: { authEnabled = $0 }),
            pendingCallbackURL: Binding(get: { pendingCallback }, set: { pendingCallback = $0 }),
            pendingSSORequestURL: Binding(get: { pendingSSO }, set: { pendingSSO = $0 }),
            openURL: { openedExternal.append($0) },
            router: router
        )
        XCTAssertFalse(showingSettingsSheet)
        XCTAssertNil(pendingCallback)
        XCTAssertNil(pendingSSO)
        XCTAssertTrue(openedExternal.isEmpty)
    }

    func testChannelListShouldDismissSheetOnlyForSSORequestsWithSessionManager() throws {
        let config = try makeConfiguration()
        let router = AppDeepLinkRouter(configuration: config)
        let ssoRequest = try XCTUnwrap(
            URL(string: "mytv://sso/authorize?caller=showbook&callback=showbook-auth://sso/callback&nonce=n6&state=s6")
        )
        let ssoCallback = try XCTUnwrap(
            URL(string: "mytv-auth://sso/callback?nonce=n6&state=s6&source=showbook")
        )

        XCTAssertTrue(
            ChannelListView.shouldDismissSheet(for: ssoRequest, hasSessionManager: true, router: router)
        )
        XCTAssertFalse(
            ChannelListView.shouldDismissSheet(for: ssoRequest, hasSessionManager: false, router: router)
        )
        XCTAssertFalse(
            ChannelListView.shouldDismissSheet(for: ssoCallback, hasSessionManager: true, router: router)
        )
    }

    func testApplyDeveloperSettingsKeepsConfigurationIDUnlessAuthOrScenarioChanged() {
        var authEnabled = true
        var stubScenario: String? = "showcase"
        let initialID = UUID()
        var configurationID = initialID

        AppDeepLinkRouter.applyDeveloperSettingsIfChanged(
            authenticationEnabled: Binding(get: { authEnabled }, set: { authEnabled = $0 }),
            stubScenario: Binding(get: { stubScenario }, set: { stubScenario = $0 }),
            configurationID: Binding(get: { configurationID }, set: { configurationID = $0 }),
            runtimeAuthenticationEnabled: true,
            runtimeStubScenario: "showcase"
        )
        XCTAssertEqual(configurationID, initialID)

        AppDeepLinkRouter.applyDeveloperSettingsIfChanged(
            authenticationEnabled: Binding(get: { authEnabled }, set: { authEnabled = $0 }),
            stubScenario: Binding(get: { stubScenario }, set: { stubScenario = $0 }),
            configurationID: Binding(get: { configurationID }, set: { configurationID = $0 }),
            runtimeAuthenticationEnabled: false,
            runtimeStubScenario: "showcase"
        )
        XCTAssertFalse(authEnabled)
        XCTAssertNotEqual(configurationID, initialID)
    }
}

import Foundation
import SwiftUI
import AuthKit

enum AppDeepLinkRoute: Equatable, Sendable {
    case callback(URL)
    case ssoRequest(URL)
    case openExternal(URL)
    case ignored
}

struct AppDeepLinkRouter: Sendable {
    let configuration: AppAuthConfiguration?
    let appID: EcosystemAppID

    init(
        configuration: AppAuthConfiguration? = .fromBundle(),
        appID: EcosystemAppID? = nil
    ) {
        self.configuration = configuration
        self.appID = appID ?? configuration?.appID ?? .myTV
    }

    func route(_ url: URL, isAuthenticationEnabled: Bool) -> AppDeepLinkRoute {
        if isAuthOrSSOCallback(url) {
            guard isAuthenticationEnabled, configuration != nil else {
                return .ignored
            }
            return .callback(url)
        }

        if let request = parseIncomingSSORequest(url) {
            if isAuthenticationEnabled, configuration != nil {
                return .ssoRequest(url)
            }
            if let unavailableURL = unavailableCallbackURL(for: request) {
                return .openExternal(unavailableURL)
            }
            return .ignored
        }

        return .ignored
    }

    @MainActor
    static func handle(
        _ url: URL,
        showingLaunchSettings: Binding<Bool>,
        showingSettingsSheet: Binding<Bool> = .constant(false),
        runtimeAuthenticationEnabled: Bool = AppRuntime.authenticationEnabled,
        authenticationEnabled: Binding<Bool>,
        pendingCallbackURL: Binding<URL?>,
        pendingSSORequestURL: Binding<URL?>,
        openURL: (URL) -> Void,
        router: AppDeepLinkRouter = AppDeepLinkRouter()
    ) {
        let wasAuthGateMounted = authenticationEnabled.wrappedValue && !showingLaunchSettings.wrappedValue
        let authAvailable = showingLaunchSettings.wrappedValue
            ? runtimeAuthenticationEnabled
            : authenticationEnabled.wrappedValue

        switch router.route(url, isAuthenticationEnabled: authAvailable) {
        case .callback(let callbackURL):
            showingSettingsSheet.wrappedValue = false
            if showingLaunchSettings.wrappedValue && runtimeAuthenticationEnabled {
                authenticationEnabled.wrappedValue = true
                showingLaunchSettings.wrappedValue = false
            }
            if !wasAuthGateMounted {
                pendingCallbackURL.wrappedValue = callbackURL
            }
        case .ssoRequest(let requestURL):
            showingSettingsSheet.wrappedValue = false
            if showingLaunchSettings.wrappedValue && runtimeAuthenticationEnabled {
                authenticationEnabled.wrappedValue = true
                showingLaunchSettings.wrappedValue = false
            }
            if !wasAuthGateMounted {
                pendingSSORequestURL.wrappedValue = requestURL
            }
        case .openExternal(let externalURL):
            openURL(externalURL)
        case .ignored:
            break
        }
    }

    private func isAuthOrSSOCallback(_ url: URL) -> Bool {
        if configuration?.accepts(url) == true {
            return true
        }
        let expectedScheme = (configuration?.callbackURL.scheme ?? appID.callbackScheme).lowercased()
        return url.scheme?.lowercased() == expectedScheme
            && url.host?.lowercased() == "sso"
            && url.path == "/callback"
    }

    private func parseIncomingSSORequest(_ url: URL) -> SSOAuthorizationRequest? {
        guard url.scheme?.lowercased() == appID.scheme.lowercased(),
              url.host?.lowercased() == "sso",
              url.path == "/authorize",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let items = components.queryItems else {
            return nil
        }

        let query = Dictionary(items.compactMap { item in
            item.value.map { (item.name, $0) }
        }, uniquingKeysWith: { _, latest in latest })

        guard let callerRaw = query["caller"],
              let caller = EcosystemAppID(rawValue: callerRaw),
              caller != appID,
              let callbackRaw = query["callback"],
              let callbackURL = URL(string: callbackRaw),
              callbackURL.scheme?.lowercased() == caller.callbackScheme.lowercased(),
              callbackURL.host?.lowercased() == "sso",
              callbackURL.path == "/callback",
              callbackURL.user == nil,
              callbackURL.password == nil,
              callbackURL.port == nil,
              callbackURL.query == nil,
              callbackURL.fragment == nil,
              let nonce = query["nonce"], !nonce.isEmpty,
              let state = query["state"], !state.isEmpty else {
            return nil
        }

        return SSOAuthorizationRequest(
            caller: caller,
            callbackURL: callbackURL,
            nonce: nonce,
            state: state
        )
    }

    private func unavailableCallbackURL(for request: SSOAuthorizationRequest) -> URL? {
        var components = URLComponents(url: request.callbackURL, resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "error", value: "unavailable"),
            URLQueryItem(name: "state", value: request.state),
            URLQueryItem(name: "source", value: appID.rawValue)
        ]
        return components?.url
    }
}

private struct AppDeepLinkModifier: ViewModifier {
    @Binding var showingLaunchSettings: Bool
    @Binding var showingSettingsSheet: Bool
    @Binding var authenticationEnabled: Bool
    @Binding var pendingCallbackURL: URL?
    @Binding var pendingSSORequestURL: URL?
    @Environment(\.openURL) private var openURL

    func body(content: Content) -> some View {
        content.onOpenURL { url in
            AppDeepLinkRouter.handle(
                url,
                showingLaunchSettings: $showingLaunchSettings,
                showingSettingsSheet: $showingSettingsSheet,
                authenticationEnabled: $authenticationEnabled,
                pendingCallbackURL: $pendingCallbackURL,
                pendingSSORequestURL: $pendingSSORequestURL,
                openURL: { openURL($0) }
            )
        }
    }
}

#if DEBUG
extension AppDeepLinkRouter {
    @MainActor
    static func applyDeveloperSettingsIfChanged(
        authenticationEnabled: Binding<Bool>,
        stubScenario: Binding<String?>,
        configurationID: Binding<UUID>,
        runtimeAuthenticationEnabled: Bool = AppRuntime.authenticationEnabled,
        runtimeStubScenario: String? = AppRuntime.stubScenario
    ) {
        guard runtimeAuthenticationEnabled != authenticationEnabled.wrappedValue
                || runtimeStubScenario != stubScenario.wrappedValue else {
            return
        }
        authenticationEnabled.wrappedValue = runtimeAuthenticationEnabled
        stubScenario.wrappedValue = runtimeStubScenario
        configurationID.wrappedValue = UUID()
    }
}
#endif

extension View {
    func routeAppDeepLinks(
        showingLaunchSettings: Binding<Bool> = .constant(false),
        showingSettingsSheet: Binding<Bool> = .constant(false),
        authenticationEnabled: Binding<Bool>,
        pendingCallbackURL: Binding<URL?>,
        pendingSSORequestURL: Binding<URL?>
    ) -> some View {
        modifier(
            AppDeepLinkModifier(
                showingLaunchSettings: showingLaunchSettings,
                showingSettingsSheet: showingSettingsSheet,
                authenticationEnabled: authenticationEnabled,
                pendingCallbackURL: pendingCallbackURL,
                pendingSSORequestURL: pendingSSORequestURL
            )
        )
    }
}

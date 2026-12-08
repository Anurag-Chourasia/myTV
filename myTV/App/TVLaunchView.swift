//
//  TVLaunchView.swift
//  myTV
//
//  Created by Anurag Chourasia on 26/01/26.
//

import SwiftUI
import DesignTokensKit
import AuthKitUI
import AuthKit
import LocalizationKit
import UIComponentsKit

extension LocalizationController: AuthLocalizing {}

struct TVLaunchView: View {
    @State private var authenticationEnabled = AppRuntime.authenticationEnabled
    @State private var pendingCallbackURL: URL?
    @State private var pendingSSORequestURL: URL?
    private let localization = LocalizationController(initialLocale: .current)
    #if DEBUG
    @State private var showingLaunchSettings = !AppRuntime.isShowcaseLaunch
    @State private var showingSettingsSheet = false
    @State private var stubScenario = AppRuntime.stubScenario
    @State private var configurationID = UUID()
    #endif

    var body: some View {
        #if DEBUG
        Group {
            if showingLaunchSettings {
                NavigationStack {
                    DeveloperSettingsView(buttonTitle: String(\CommonStrings.developerOpenApp)) {
                        authenticationEnabled = AppRuntime.authenticationEnabled
                        stubScenario = AppRuntime.stubScenario; showingLaunchSettings = false
                    }
                }
            } else {
                VStack(spacing: \.zero) {
                    if AppRuntime.isShowcaseMode { ShowcaseBadgeView { showingSettingsSheet = true } }
                    appContent.id(configurationID)
                }
                .sheet(isPresented: $showingSettingsSheet) {
                    NavigationStack {
                        DeveloperSettingsView(buttonTitle: String(\CommonStrings.close)) {
                            showingSettingsSheet = false
                            AppDeepLinkRouter.applyDeveloperSettingsIfChanged(
                                authenticationEnabled: $authenticationEnabled,
                                stubScenario: $stubScenario, configurationID: $configurationID)
                        }
                    }
                }
            }
        }
        .background(\.background)
        .environment(\.layoutDirection, localization.isRightToLeft ? .rightToLeft : .leftToRight)
        .routeAppDeepLinks(
            showingLaunchSettings: $showingLaunchSettings, showingSettingsSheet: $showingSettingsSheet,
            authenticationEnabled: $authenticationEnabled,
            pendingCallbackURL: $pendingCallbackURL, pendingSSORequestURL: $pendingSSORequestURL
        )
        .background(DebugSettingsPresenter(isLaunchSettingsVisible: showingLaunchSettings) {
            AppDeepLinkRouter.applyDeveloperSettingsIfChanged(
                authenticationEnabled: $authenticationEnabled,
                stubScenario: $stubScenario, configurationID: $configurationID)
        })
        #else
        appContent.background(\.background)
            .environment(\.layoutDirection, localization.isRightToLeft ? .rightToLeft : .leftToRight)
            .routeAppDeepLinks(
                authenticationEnabled: $authenticationEnabled,
                pendingCallbackURL: $pendingCallbackURL, pendingSSORequestURL: $pendingSSORequestURL
            )
        #endif
    }

    @ViewBuilder private var appContent: some View {
        if authenticationEnabled {
            AppAuthGate(brand: .myTV, backendFactory: AppDI.shared.authBackendFactory,
                        localizer: localization, pendingCallbackURL: $pendingCallbackURL,
                        pendingSSORequestURL: $pendingSSORequestURL) { user, sessionManager in
                ChannelListView(
                    viewModel: AppDI.shared.makeChannelListViewModel(ownerID: user.id),
                    user: user, sessionManager: sessionManager,
                    makeStreamListViewModel: { AppDI.shared.makeStreamListViewModel() },
                    makeAboutViewModel: { AppDI.shared.makeAboutViewModel() }
                ).id(user.id)
            }
        } else {
            ChannelListView(
                viewModel: AppDI.shared.makeChannelListViewModel(),
                makeStreamListViewModel: { AppDI.shared.makeStreamListViewModel() },
                makeAboutViewModel: { AppDI.shared.makeAboutViewModel() })
        }
    }
}

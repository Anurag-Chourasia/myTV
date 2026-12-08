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
    private let localization = LocalizationController(initialLocale: .current)
    #if DEBUG
    @State private var showingLaunchSettings = !AppRuntime.isShowcaseLaunch
    @State private var showingSettingsSheet = false
    @State private var configurationID = UUID()
    @State private var pendingCallbackURL: URL?
    #endif

    var body: some View {
        #if DEBUG
        Group {
            if showingLaunchSettings {
                NavigationStack {
                    DeveloperSettingsView(buttonTitle: String(\CommonStrings.developerOpenApp)) {
                        authenticationEnabled = AppRuntime.authenticationEnabled; showingLaunchSettings = false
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
                            showingSettingsSheet = false; authenticationEnabled = AppRuntime.authenticationEnabled
                            configurationID = UUID()
                        }
                    }
                }
            }
        }
        .background(\.background)
        .environment(\.layoutDirection, localization.isRightToLeft ? .rightToLeft : .leftToRight)
        .onOpenURL { handleDebugOpenURL($0) }
        .background(DebugSettingsPresenter(isLaunchSettingsVisible: showingLaunchSettings) {
            authenticationEnabled = AppRuntime.authenticationEnabled
            configurationID = UUID()
        })
        #else
        appContent.background(\.background)
            .environment(\.layoutDirection, localization.isRightToLeft ? .rightToLeft : .leftToRight)
        #endif
    }

    #if DEBUG
    private func handleDebugOpenURL(_ url: URL) {
        guard AppAuthConfiguration.fromBundle()?.accepts(url) == true else { return }
        pendingCallbackURL = url
        if showingLaunchSettings && AppRuntime.authenticationEnabled {
            authenticationEnabled = true
            showingLaunchSettings = false
        }
    }
    #endif

    @ViewBuilder private var appContent: some View {
        if authenticationEnabled {
            #if DEBUG
            let callbackBinding = $pendingCallbackURL
            #else
            let callbackBinding = Binding<URL?>.constant(nil)
            #endif
            AppAuthGate(brand: .myTV, backendFactory: AppDI.shared.authBackendFactory,
                        localizer: localization, pendingCallbackURL: callbackBinding) { user, sessionManager in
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
                makeAboutViewModel: { AppDI.shared.makeAboutViewModel() }
            )
        }
    }
}

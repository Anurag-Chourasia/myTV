//
//  ChannelListUserSettingsSheetView.swift
//  myTV
//

import SwiftUI
import LocalizationKit
import AuthKit
import AuthKitUI

struct ChannelListUserSettingsSheetView: View {
    let resolvedUser: AuthUser?
    let sessionManager: SessionManager?
    let navigationTitle: String
    let makeAboutViewModel: () -> AboutViewModel
    let onDismiss: () -> Void

    var body: some View {
        let about = UserSettingsAboutConfiguration(
            appName: navigationTitle,
            version: AppRuntime.version,
            build: AppRuntime.build,
            disclaimerTitle: String(\MyTVStrings.aboutDisclaimerTitle),
            disclaimerText: String(\MyTVStrings.aboutDisclaimerText),
            githubReadmeURL: URL(string: "https://github.com/Anurag-Chourasia/myTV#readme")
        )
        if let sessionManager {
            UserSettingsSheet(
                session: sessionManager,
                aboutConfiguration: about,
                currentAppScheme: "mytv",
                resetRedirectURL: AppAuthConfiguration.fromBundle()?.callbackURL,
                onDismiss: onDismiss,
                developerContent: { ChannelListAboutSheetView(viewModel: makeAboutViewModel()) }
            )
        } else {
            UserSettingsSheet(
                user: resolvedUser,
                aboutConfiguration: about,
                currentAppScheme: "mytv",
                onSignOut: onDismiss,
                onDeleteAccount: onDismiss,
                onDismiss: onDismiss,
                developerContent: { ChannelListAboutSheetView(viewModel: makeAboutViewModel()) }
            )
        }
    }
}

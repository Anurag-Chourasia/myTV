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
        UserSettingsSheet(
            session: sessionManager,
            user: resolvedUser,
            isLoading: sessionManager?.isLoading ?? false,
            aboutConfiguration: UserSettingsAboutConfiguration(
                appName: navigationTitle,
                version: AppRuntime.version,
                build: AppRuntime.build,
                disclaimerTitle: String(\MyTVStrings.aboutDisclaimerTitle),
                disclaimerText: String(\MyTVStrings.aboutDisclaimerText),
                githubReadmeURL: URL(string: "https://github.com/Anurag-Chourasia/myTV#readme")
            ),
            currentAppScheme: "mytv",
            onSaveProfile: { email, first, last, phone in
                Task {
                    await sessionManager?.updateProfile(
                        email: email, firstName: first, lastName: last, phone: phone
                    )
                }
            },
            onSendOTP: { try await sessionManager?.sendPasswordResetOTP() },
            onChangePassword: { current, new, otp in
                try await sessionManager?.changePassword(
                    currentPassword: current, newPassword: new, otpCode: otp
                )
            },
            onUpdatePassword: { await sessionManager?.updatePassword($0) },
            onSignOut: {
                Task {
                    await sessionManager?.signOut()
                    onDismiss()
                }
            },
            onDeleteAccount: {
                Task {
                    await sessionManager?.deleteAccount()
                    onDismiss()
                }
            },
            onDismiss: onDismiss,
            developerContent: { ChannelListAboutSheetView(viewModel: makeAboutViewModel()) }
        )
    }
}

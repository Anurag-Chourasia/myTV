//
//  ChannelListSheetView.swift
//  myTV
//
//  Created by Anurag Chourasia on 26/01/26.
//

import SwiftUI
import AuthKit

struct ChannelListSheetView: View {
    let sheet: ChannelListView.ActiveSheet
    let resolvedUser: AuthUser?
    let sessionManager: SessionManager?
    let navigationTitle: String
    let makeAboutViewModel: () -> AboutViewModel
    @Binding var activeSheet: ChannelListView.ActiveSheet?

    var body: some View {
        switch sheet {
        case .about:
            ChannelListAboutSheetView(
                viewModel: makeAboutViewModel(),
                onClose: { activeSheet = nil }
            )
        case .userSettings:
            ChannelListUserSettingsSheetView(
                resolvedUser: resolvedUser,
                sessionManager: sessionManager,
                navigationTitle: navigationTitle,
                makeAboutViewModel: makeAboutViewModel,
                onDismiss: { activeSheet = nil }
            )
        }
    }
}

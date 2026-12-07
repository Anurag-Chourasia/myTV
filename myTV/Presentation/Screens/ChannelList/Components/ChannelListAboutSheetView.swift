//
//  ChannelListAboutSheetView.swift
//  myTV
//

import SwiftUI
import DesignTokensKit
import LocalizationKit
import UIComponentsKit

struct ChannelListAboutSheetView: View {
    let viewModel: AboutViewModel
    var onClose: (() -> Void)?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            AboutView(viewModel: viewModel)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            if let onClose { onClose() } else { dismiss() }
                        } label: {
                            Image(\.close)
                        }
                        .accessibilityLabel(\.developerCloseProfile)
                    }
                }
        }
    }
}

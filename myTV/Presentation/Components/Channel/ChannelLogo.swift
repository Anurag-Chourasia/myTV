//
//  ChannelLogo.swift
//  myTV
//
//  Created by Anurag Chourasia on 25/01/26.
//

import SwiftUI
import DesignTokensKit
import LocalizationKit

struct ChannelLogo: View {
    let url: URL?
    @State private var previewPresented = false
    var height: CGFloat = DesignMetric.p40
    var width: CGFloat = DesignMetric.p40

    var body: some View {
        CachedAsyncImage(url: url) {
            ZStack {
                Rectangle()
                    .fill(\.surface)

                Image(\.tv)
                    .foregroundColor(\.secondary)
            }
        }
        .scaledToFit()
        .frame(width: width, height: height)
        .background(\.clear)
        .cornerRadius(\.six)
        .contentShape(Rectangle())
        .highPriorityGesture(LongPressGesture().onEnded { _ in
            if AppRuntime.logoPreviewEnabled { previewPresented = true }
        })
        .accessibilityLabel(\.channelLogo)
        .accessibilityActions {
            if AppRuntime.logoPreviewEnabled {
                Button(String(\MyTVStrings.channelLogoPreview)) { previewPresented = true }
            }
        }
        .sheet(isPresented: $previewPresented) { ChannelLogoPreview(url: url) }
    }
}

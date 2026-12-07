//
//  MultiSelectRowView.swift
//  myTV
//
//  Created by Anurag Chourasia on 26/01/26.
//

import SwiftUI
import DesignTokensKit
import LocalizationKit

struct MultiSelectRowView: View {
    @ObservedObject var viewModel: MultiSelectViewModel
    let option: String

    var body: some View {
        Button {
            viewModel.toggle(option)
        } label: {
            HStack {
                Text(viewModel.labelForOption(option))
                Spacer()
                selectionIndicator(isSelected: viewModel.isSelected(option))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(viewModel.labelForOption(option)))
        .accessibilityValue(
            viewModel.isSelected(option) ? Text(\.a11ySelected) : Text("")
        )
    }

    @ViewBuilder
    private func selectionIndicator(isSelected: Bool) -> some View {
        if viewModel.allowsMultipleSelection {
            if isSelected {
                Image(\.checkmarkCircleFill)
                    .foregroundColor(\.primary)
                    .accessibilityHidden(true)
            }
        } else {
            Image(isSelected ? \.largecircleFillCircle : \.circle)
                .foregroundColor(isSelected ? \.primary : \.secondary)
                .accessibilityHidden(true)
        }
    }
}

//
//  MultiSelectView.swift
//  myTV
//
//  Created by Anurag Chourasia on 23/01/26.
//

import SwiftUI
import DesignTokensKit
import LocalizationKit
import UIComponentsKit

struct MultiSelectView: View {
    @Binding private var committedSelection: Set<String>
    @StateObject private var viewModel: MultiSelectViewModel
    @Environment(\.dismiss) private var dismiss

    init(
        title: String,
        options: [String],
        selection: Binding<Set<String>>,
        allowsMultipleSelection: Bool = true,
        labelForOption: @escaping (String) -> String = { $0 },
        sortKeyForOption: @escaping (String) -> String = { $0 },
        haptics: HapticService = HapticServiceImpl()
    ) {
        self._committedSelection = selection
        _viewModel = StateObject(
            wrappedValue: MultiSelectViewModel(
                title: title,
                options: options,
                initialSelection: selection.wrappedValue,
                allowsMultipleSelection: allowsMultipleSelection,
                labelForOption: labelForOption,
                sortKeyForOption: sortKeyForOption,
                haptics: haptics
            )
        )
    }

    var body: some View {
        List {
            Section {
                Button(String(\CommonStrings.clear), role: .destructive) { viewModel.clear() }
                    .disabled(viewModel.draftSelection.isEmpty)
            }

            if !viewModel.selectedOptions.isEmpty {
                Section(viewModel.selectedSectionTitle) {
                    ForEach(viewModel.selectedOptions, id: \.self) { option in
                        MultiSelectRowView(viewModel: viewModel, option: option)
                    }
                }
            }

            Section(viewModel.allSectionTitle) {
                ForEach(viewModel.unselectedOptions, id: \.self) { option in
                    MultiSelectRowView(viewModel: viewModel, option: option)
                }
            }
        }
        .navigationTitle(viewModel.title)
        .screenTools()
        .tint(\.action)
        .searchable(
            text: $viewModel.searchText,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: viewModel.searchPrompt
        )
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    committedSelection = viewModel.apply()
                    dismiss()
                } label: {
                    Image(\.checkmark)
                }
                .disabled(!viewModel.canApply)
                .accessibilityLabel(Text(viewModel.applyButtonTitle))
            }
        }
    }
}

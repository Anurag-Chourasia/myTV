//
//  ChannelListSortMenu.swift
//  myTV
//
//  Created by Anurag Chourasia on 26/01/26.
//

import SwiftUI
import DesignTokensKit

struct ChannelListSortMenu: View {
    @ObservedObject var viewModel: ChannelListViewModel

    var body: some View {
        groupByMenu
        sortingMenu
    }

    private var groupByMenu: some View {
        Menu {
            ForEach(ChannelListViewModel.Grouping.allCases) { grouping in
                Button { viewModel.setGrouping(grouping) } label: {
                    selectionLabel(title: grouping.title, isSelected: viewModel.grouping == grouping)
                }
            }
        } label: {
            Label(viewModel.groupByMenuTitle, \.squareGrid2x2)
        }
    }

    private var sortingMenu: some View {
        Menu {
            Section(viewModel.sectionSortingTitle) {
                ForEach(ChannelListViewModel.SortOrder.allCases) { order in
                    Button { viewModel.setSectionSort(order) } label: {
                        selectionLabel(title: order.title, isSelected: viewModel.sectionSort == order)
                    }
                }
            }
            Divider()
            Section(viewModel.channelSortingTitle) {
                ForEach(ChannelListViewModel.SortOrder.allCases) { order in
                    Button { viewModel.setChannelSort(order) } label: {
                        selectionLabel(title: order.title, isSelected: viewModel.channelSort == order)
                    }
                }
            }
        } label: {
            Label(viewModel.sortingMenuTitle, \.arrowUpArrowDown)
        }
    }

    @ViewBuilder
    private func selectionLabel(title: String, isSelected: Bool) -> some View {
        if isSelected { Label(title, \.checkmark) } else { Text(title) }
    }
}

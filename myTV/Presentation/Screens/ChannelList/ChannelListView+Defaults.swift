//
//  ChannelListView+Defaults.swift
//  myTV
//
//  Created by Anurag Chourasia on 26/01/26.
//

import Foundation

extension ChannelListView {
    static func defaultStreamListViewModel() -> StreamListViewModel {
        #if DEBUG
        return StreamListViewModel(
            fetchStreams: DefaultFetchStreamsForChannelUseCase(
                repository: DeveloperStubRepository(scenario: "empty")
            ),
            reachability: ReachabilityServiceImpl(),
            haptics: HapticServiceImpl()
        )
        #else
        return AppDI.shared.makeStreamListViewModel()
        #endif
    }

    static func defaultAboutViewModel() -> AboutViewModel {
        AboutViewModel(reachability: ReachabilityServiceImpl(), haptics: HapticServiceImpl())
    }
}

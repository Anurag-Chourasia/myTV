//
//  StreamListViewModel.swift
//  myTV
//
//  Created by Anurag Chourasia on 23/01/26.
//

import LocalizationKit
import Foundation
import Combine
import AVKit
import UIKit

@MainActor
final class StreamListViewModel: ObservableObject {

    // MARK: - UI State
    enum UIState {
        case loading
        case loaded
        case empty
        case error(String)
    }

    // MARK: - Published
    @Published private(set) var state: UIState = .loading
    @Published private(set) var streams: [Stream] = []
    @Published var isPreparingPlayback = false
    @Published var player: AVPlayer?
    @Published var isPresentingPlayer = false
    @Published var playbackError: String?
    @Published var showOfflineBanner = false

    // MARK: - Dependencies
    private let fetchStreams: any FetchStreamsForChannelUseCase
    let reachability: ReachabilityService
    let haptics: HapticService
    let notificationCenter: NotificationCenter

    // MARK: - Internal
    var cancellables = Set<AnyCancellable>()
    var lastChannelId: String?
    private var loadStreamsTask: Task<Void, Never>?

    var playbackQueue: [Stream] = []
    var currentStreamIndex = 0
    var isAttemptingPlayback = false
    var sessionID = UUID()

    var playerFailureObserver: NSObjectProtocol?
    var statusObserver: NSKeyValueObservation?
    var audioInterruptionObserver: NSObjectProtocol?
    var audioRouteChangeObserver: NSObjectProtocol?
    var backgroundObserver: NSObjectProtocol?

    // MARK: - Init
    init(
        fetchStreams: any FetchStreamsForChannelUseCase,
        reachability: ReachabilityService,
        haptics: HapticService,
        notificationCenter: NotificationCenter = .default
    ) {
        self.fetchStreams = fetchStreams
        self.reachability = reachability
        self.haptics = haptics
        self.notificationCenter = notificationCenter
        observeReachability()
        observeSystemAudioAndLifecycle()
    }

    deinit {
        if let observer = audioInterruptionObserver { notificationCenter.removeObserver(observer) }
        if let observer = audioRouteChangeObserver { notificationCenter.removeObserver(observer) }
        if let observer = backgroundObserver { notificationCenter.removeObserver(observer) }
        if let observer = playerFailureObserver { notificationCenter.removeObserver(observer) }
        loadStreamsTask?.cancel()
    }
}

extension StreamListViewModel {
    var offlineBannerViewModel: OfflineBannerViewModel { .default }
    var loadingViewModel: LoadingViewModel { .streamPreparationDefault }
    var emptyStateTitle: String { String(\MyTVStrings.streamListEmptyTitle) }
    var emptyStateMessage: String { String(\MyTVStrings.streamListEmptyMessage) }
    var playbackErrorTitle: String { String(\MyTVStrings.playbackErrorTitle) }
    var okButtonTitle: String { String(\CommonStrings.ok) }
    var isShowingPlaybackError: Bool { playbackError != nil }

    func loadStreams(channelId: String) async {
        loadStreamsTask?.cancel()
        lastChannelId = channelId
        state = .loading

        let task = Task { [fetchStreams] () throws -> [Stream] in
            try Task.checkCancellation()
            let result = try await fetchStreams.execute(channelId: channelId)
            try Task.checkCancellation()
            return result
        }
        loadStreamsTask = Task { [weak self] in
            do {
                let result = try await task.value
                guard !Task.isCancelled, let self else { return }
                self.streams = result
                self.state = result.isEmpty ? .empty : .loaded
            } catch is CancellationError {
            } catch {
                guard !Task.isCancelled, let self else { return }
                self.streams = []
                self.state = .error(error.localizedDescription)
            }
        }
        await loadStreamsTask?.value
    }

    func loadIfNeeded(channelId: String) async {
        guard case .loading = state else { return }
        await loadStreams(channelId: channelId)
    }

    func reload(channelId: String) async {
        await loadStreams(channelId: channelId)
    }

    func dismissPlayer() { teardown() }
    func clearPlaybackError() { playbackError = nil }
}

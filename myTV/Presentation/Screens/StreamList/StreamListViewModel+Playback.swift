//
//  StreamListViewModel+Playback.swift
//  myTV
//
//  Created by Anurag Chourasia on 23/01/26.
//

import LocalizationKit
import Foundation
import Combine
import AVKit

extension StreamListViewModel {
    func playWithFallback(
        startingFrom stream: Stream,
        allStreams: [Stream]
    ) {
        haptics.impact(.light)
        guard !allStreams.isEmpty else {
            playbackError = String(\MyTVStrings.streamListEmptyTitle)
            return
        }

        guard let startIndex = allStreams.firstIndex(of: stream) else {
            playbackError = String(\MyTVStrings.playbackErrorTitle)
            return
        }

        teardown()
        ActivePlaybackRegistry.shared.registerActive(self)

        sessionID = UUID()
        playbackQueue = allStreams
        currentStreamIndex = startIndex
        isAttemptingPlayback = true
        isPreparingPlayback = true
        attemptPlay(for: sessionID)
    }

    func teardown() {
        sessionID = UUID()
        isAttemptingPlayback = false
        isPresentingPlayer = false
        isPreparingPlayback = false
        removePlayerObservers()
        player?.replaceCurrentItem(with: nil)
        player?.pause()
        player = nil
    }

    func attemptPlay(for targetSession: UUID) {
        guard isAttemptingPlayback, targetSession == sessionID else { return }

        guard currentStreamIndex < playbackQueue.count else {
            teardown()
            playbackError = String(\MyTVStrings.noWorkingStreams)
            return
        }

        play(stream: playbackQueue[currentStreamIndex], for: targetSession)
    }

    func play(stream: Stream, for targetSession: UUID) {
        guard isAttemptingPlayback, targetSession == sessionID else { return }

        guard let url = URL(string: stream.url) else {
            handlePlaybackFailure(message: String(\MyTVStrings.invalidStreamURL), for: targetSession)
            return
        }

        removePlayerObservers()

        let item = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: item)
        player.allowsExternalPlayback = true
        player.audiovisualBackgroundPlaybackPolicy = .continuesIfPossible
        self.player = player
        self.playbackError = nil

        statusObserver = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            guard let self else { return }

            Task { @MainActor in
                guard self.isAttemptingPlayback,
                      self.sessionID == targetSession,
                      self.player?.currentItem === item else { return }

                switch item.status {
                case .readyToPlay:
                    self.isPreparingPlayback = false
                    self.isPresentingPlayer = true
                    self.haptics.notification(.success)
                    if let channelId = self.lastChannelId {
                        self.onChannelPlayed?(channelId)
                    }

                case .failed:
                    self.handlePlaybackFailure(
                        message: item.error?.localizedDescription
                            ?? String(\MyTVStrings.cannotPlayStream),
                        for: targetSession
                    )

                case .unknown:
                    break

                @unknown default:
                    break
                }
            }
        }

        playerFailureObserver = notificationCenter.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: item,
            queue: nil
        ) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                guard self.isAttemptingPlayback,
                      self.sessionID == targetSession,
                      self.player?.currentItem === item else { return }
                self.handlePlaybackFailure(message: String(\MyTVStrings.cannotPlayStream), for: targetSession)
            }
        }
    }

    func handlePlaybackFailure(message: String, for targetSession: UUID) {
        guard isAttemptingPlayback, targetSession == sessionID else { return }
        removePlayerObservers()
        currentStreamIndex += 1

        if currentStreamIndex < playbackQueue.count {
            attemptPlay(for: targetSession)
        } else {
            isPreparingPlayback = false
            teardown()
            playbackError = message
            haptics.notification(.error)
        }
    }

    func removePlayerObservers() {
        if let observer = playerFailureObserver {
            notificationCenter.removeObserver(observer)
            playerFailureObserver = nil
        }
        statusObserver = nil
    }
}

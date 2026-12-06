//
//  StreamListViewModel+Lifecycle.swift
//  myTV
//
//  Created by Anurag Chourasia on 23/01/26.
//

import Foundation
import Combine
import AVKit
import UIKit

extension StreamListViewModel {
    func observeReachability() {
        showOfflineBanner = !reachability.isOnline
        reachability.isOnlinePublisher
            .receive(on: RunLoop.main)
            .sink { [weak self] isOnline in
                guard let self else { return }
                showOfflineBanner = !isOnline

                guard
                    isOnline,
                    !isAttemptingPlayback,
                    case .error = state,
                    let channelId = lastChannelId
                else { return }

                Task {
                    await self.loadStreams(channelId: channelId)
                }
            }
            .store(in: &cancellables)
    }

    func observeSystemAudioAndLifecycle() {
        #if canImport(UIKit) && !os(macOS)
        audioInterruptionObserver = notificationCenter.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor [weak self] in
                self?.handleAudioInterruption(notification)
            }
        }

        audioRouteChangeObserver = notificationCenter.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor [weak self] in
                self?.handleAudioRouteChange(notification)
            }
        }

        backgroundObserver = notificationCenter.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleDidEnterBackground()
            }
        }
        #endif
    }

    #if canImport(UIKit) && !os(macOS)
    func handleAudioInterruption(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
              let interruptionType = AVAudioSession.InterruptionType(rawValue: typeValue) else { return }

        switch interruptionType {
        case .began:
            player?.pause()
        case .ended:
            if let optionsValue = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt {
                let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
                if options.contains(.shouldResume), isPresentingPlayer {
                    player?.play()
                }
            }
        @unknown default:
            break
        }
    }

    func handleAudioRouteChange(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let reasonValue = userInfo[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: reasonValue) else { return }

        if reason == .oldDeviceUnavailable {
            player?.pause()
        }
    }

    func handleDidEnterBackground() {
        if isPresentingPlayer {
            player?.pause()
        }
    }
    #endif
}

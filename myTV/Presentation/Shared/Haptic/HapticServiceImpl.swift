//
//  HapticServiceImpl.swift
//  myTV
//
//  Created by Anurag Chourasia on 24/01/26.
//

import UIKit
import HapticFeedbackKit

@MainActor
private enum SharedHapticKit {
    static let service = HapticFeedbackKit.HapticServiceImpl()
}

final class HapticServiceImpl: HapticService, Sendable {

    func selection() {
        performHaptic { SharedHapticKit.service.selection() }
    }

    func impact(_ style: ImpactStyle) {
        performHaptic { SharedHapticKit.service.impact(style.kitStyle) }
    }

    func notification(_ type: NotificationType) {
        performHaptic { SharedHapticKit.service.notification(type.kitType) }
    }

    private func performHaptic(_ action: @escaping @MainActor () -> Void) {
        if Thread.isMainThread {
            MainActor.assumeIsolated {
                guard AppRuntime.hapticsEnabled, !UIAccessibility.isReduceMotionEnabled else { return }
                action()
            }
        } else {
            Task { @MainActor in
                guard AppRuntime.hapticsEnabled, !UIAccessibility.isReduceMotionEnabled else { return }
                action()
            }
        }
    }
}

private extension ImpactStyle {
    var kitStyle: HapticFeedbackKit.ImpactStyle {
        switch self {
        case .light: return .light
        case .medium: return .medium
        case .heavy: return .heavy
        }
    }
}

private extension NotificationType {
    var kitType: HapticFeedbackKit.NotificationType {
        switch self {
        case .success: return .success
        case .warning: return .warning
        case .error: return .error
        }
    }
}

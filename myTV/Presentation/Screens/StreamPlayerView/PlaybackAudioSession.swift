import AVKit
import Foundation
import FoundationKit

/// Audio-session configuration can block too, so keep it off the UI executor.
enum PlaybackAudioSession {
    private nonisolated static let queue = DispatchQueue(label: "myTV.playback-audio-session")
    private nonisolated static let logger: any AppLogger = UnifiedLogger(subsystem: "com.mytv.player", category: "audio")

    nonisolated static func activate() {
        queue.async {
            do {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.playback, mode: .moviePlayback)
                if #available(iOS 27.0, *) {
                    session.activate(options: []) { activated, error in
                        if let error {
                            logger.log("Failed to activate AVAudioSession: \(error.localizedDescription)", level: .error)
                        } else if !activated {
                            logger.log("AVAudioSession activation did not complete.", level: .warning)
                        }
                    }
                } else {
                    try session.setActive(true)
                }
            } catch {
                logger.log("Failed to set up AVAudioSession: \(error.localizedDescription)", level: .error)
            }
        }
    }
}

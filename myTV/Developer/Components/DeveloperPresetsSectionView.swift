#if DEBUG
import SwiftUI
import DesignTokensKit
import LocalizationKit
import UIComponentsKit

struct DeveloperPresetsSectionView: View {
    @Binding var source: String
    @Binding var scenario: String
    var onContinue: () -> Void

    var body: some View {
        Section(header: Text(\.developerQuickPresets)) {
            Button {
                source = "stub"
                scenario = "showcase"
                onContinue()
            } label: {
                Label(Text(\.developerPresetShowcase), \.sparkles)
            }
            .accessibilityIdentifier(.developerPresetShowcase)

            Button {
                source = "stub"
                scenario = "empty"
                onContinue()
            } label: {
                Label(Text(\.developerPresetEmpty), \.tray)
            }
            .accessibilityIdentifier(.developerPresetEmpty)

            Button {
                source = "stub"
                scenario = "offline"
                onContinue()
            } label: {
                Label(Text(\.developerPresetOffline), \.wifiSlash)
            }
            .accessibilityIdentifier(.developerPresetOffline)

            Button {
                source = "live"
                onContinue()
            } label: {
                Label(Text(\.developerPresetLiveDirectory), \.globe)
            }
            .accessibilityIdentifier(.developerPresetLive)
        }
    }
}
#endif

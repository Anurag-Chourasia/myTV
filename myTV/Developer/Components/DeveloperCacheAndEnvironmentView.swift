#if DEBUG
import SwiftUI
import LocalizationKit
import UIComponentsKit

struct DeveloperCacheAndEnvironmentView: View {
    let cacheSummary: String
    @Binding var source: String
    @Binding var scenario: String
    var onPurgeCache: () -> Void

    var body: some View {
        Section(header: Text(\.developerCacheAndOffline)) {
            LabeledContent(
                String(\.developerDiskCache),
                value: cacheSummary.isEmpty ? String(\.developerChecking) : cacheSummary
            )
            Button(role: .destructive, action: onPurgeCache) {
                Text(\.developerPurgeChannelCache)
            }
            .accessibilityIdentifier(.developerPurgeCache)
        }
        Section(header: Text(\.developerEnvironment)) {
            Picker(String(\.developerDataSource), selection: $source) {
                Text(\.channelDeveloperLive).tag("live")
                Text(\CommonStrings.developerSourceStub).tag("stub")
            }
            if source == "stub" {
                Picker(String(\.developerScenario), selection: $scenario) {
                    Text(\.developerPresetShowcase).tag("showcase")
                    Text(\.developerScenarioSuccess).tag("success")
                    Text(\.developerScenarioEmpty).tag("empty")
                    Text(\.developerScenarioOffline).tag("offline")
                }
            }
            Text(\.channelDeveloperStubNote)
        }
    }
}
#endif

#if DEBUG
import SwiftUI
import DesignTokensKit
import LocalizationKit
import UIComponentsKit

struct DeveloperVersionAndSupportView: View {
    @Binding var version: String
    @Binding var build: String
    var onReset: () -> Void

    var body: some View {
        Section(header: Text(\.developerVersionSimulation)) {
            LabeledContent(String(\.developerInstalledVersion), value: Bundle.main.appVersion)
            LabeledContent(String(\.developerInstalledBuild), value: Bundle.main.buildNumber)
            TextField(String(\.developerSimulatedVersion), text: $version)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            TextField(String(\.developerSimulatedBuild), text: $build)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            Text(\.channelDeveloperVersionNote)
        }
        Section(header: Text(\.developerPrivacySupport)) {
            if let privacyURL = URL(
                string: "https://github.com/Anurag-Chourasia/myTV/blob/main/Docs/PrivacyInventory.md"
            ) {
                Link(destination: privacyURL) {
                    Label(Text(\.developerPrivacyPolicy), \.handRaised)
                }
                .accessibilityIdentifier(.developerPrivacyPolicy)
            }

            if let supportURL = URL(string: "mailto:anuragchourasiaios@gmail.com") {
                Link(destination: supportURL) {
                    Label(Text(\.developerSupport), \.envelope)
                }
                .accessibilityIdentifier(.developerSupport)
            }

            Text(\.channelDeveloperPrivacy)
                .font(\.caption)
                .foregroundColor(\.secondary)
        }
        Section {
            Button(role: .destructive, action: onReset) {
                Text(\.developerResetSettings)
            }
        }
    }
}
#endif

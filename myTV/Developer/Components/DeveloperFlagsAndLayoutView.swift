#if DEBUG
import SwiftUI
import LocalizationKit
import UIComponentsKit

struct DeveloperFlagsAndLayoutView: View {
    @Binding var authentication: Bool
    @Binding var haptics: Bool
    @Binding var preview: Bool
    @Binding var logs: Bool
    @Binding var layout: String

    var body: some View {
        Section(header: Text(\.developerFeatureFlags)) {
            Toggle(isOn: $authentication) {
                Text(\.developerAuthentication)
            }
            .accessibilityIdentifier(.developerAuthentication)
            Text(\.channelDeveloperAuthNote)

            Toggle(String(\MyTVStrings.channelDeveloperHaptics), isOn: $haptics)
            Toggle(String(\MyTVStrings.channelDeveloperLogoPreview), isOn: $preview)
        }
        Section(header: Text(\.developerDebugLogs)) {
            Toggle(isOn: $logs) {
                Text(\.developerHttpLogs)
            }
            Text(\.channelDeveloperLogsNote)
        }
        Section(String(\MyTVStrings.layoutMenuTitle)) {
            Picker(String(\MyTVStrings.channelDeveloperLayout), selection: $layout) {
                Text(\MyTVStrings.layoutList).tag("list")
                Text(\MyTVStrings.layoutGrid).tag("grid")
            }
        }
        Section(String(\MyTVStrings.appearanceMenuTitle)) {
            AppearanceMenu(
                title: String(\MyTVStrings.appearanceMenuTitle),
                systemTitle: String(\MyTVStrings.appearanceSystem),
                lightTitle: String(\MyTVStrings.appearanceLight),
                darkTitle: String(\MyTVStrings.appearanceDark),
                onSelection: { AppDI.shared.getHaptics().selection() }
            )
        }
    }
}
#endif

#if DEBUG
import SwiftUI
import DesignTokensKit
import LocalizationKit
import UIComponentsKit

struct DeveloperSettingsView: View {
    var buttonTitle = String(\MyTVStrings.applyAndClose)
    var onContinue: () -> Void
    var cacheSummaryOverride: String?
    @AppStorage("developer.source") private var source = "live"
    @AppStorage("developer.scenario") private var scenario = "success"
    @AppStorage("developer.httpLogs") private var logs = ProcessInfo.processInfo.environment["HTTP_LOGGING"] == "1"
    @AppStorage("developer.authentication") private var authentication = false
    @AppStorage("developer.haptics") private var haptics = true
    @AppStorage("developer.logoPreview") private var preview = true
    @AppStorage("developer.version") private var version = ""
    @AppStorage("developer.build") private var build = ""
    @AppStorage("channelLayout") private var layout = "list"
    @State private var cacheSummary = ""

    private let manageCache: any ManageChannelCacheUseCase = AppDI.shared.makeManageChannelCacheUseCase()

    var body: some View {
        Form {
            Section {
                Text(\.developerSettingsSubtitleMyTV)
                Button(buttonTitle, action: onContinue)
                    .accessibilityIdentifier(.developerOpenApp)
            }
            DeveloperPresetsSectionView(source: $source, scenario: $scenario, onContinue: onContinue)
            DeveloperCacheAndEnvironmentView(
                cacheSummary: cacheSummary,
                source: $source,
                scenario: $scenario,
                onPurgeCache: purgeCache
            )
            DeveloperFlagsAndLayoutView(
                authentication: $authentication,
                haptics: $haptics,
                preview: $preview,
                logs: $logs,
                layout: $layout
            )
            DeveloperVersionAndSupportView(version: $version, build: $build, onReset: resetSettings)
        }
        .navigationTitle(Text(\.developerSettingsTitle))
        .navigationBarTitleDisplayMode(.inline)
        .tint(\.primary)
        .toggleStyle(SwitchToggleStyle(tint: ColorTheme.default.green))
        .onAppear { refreshCacheSummary() }
    }

    private func purgeCache() {
        Task {
            try? await manageCache.clearCache()
            refreshCacheSummary()
        }
    }

    private func resetSettings() {
        source = "live"
        scenario = "success"
        logs = false
        authentication = false
        haptics = true
        preview = true
        version = ""
        build = ""
    }

    private func refreshCacheSummary() {
        if let cacheSummaryOverride {
            cacheSummary = cacheSummaryOverride
            return
        }
        let count = manageCache.getCachedEntryCount()
        if count == 0 {
            cacheSummary = String(\MyTVStrings.developerCacheEmpty)
        } else {
            cacheSummary = String(
                \MyTVStrings.developerCacheSummary,
                arguments: [count, manageCache.getFormattedCacheSize()]
            )
        }
    }
}
#endif

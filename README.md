# MyTV

A SwiftUI iOS IPTV catalog and live stream player built with **Clean Architecture + MVVM**, Swift 6 strict concurrency,
atomic offline catalog caching (`ADR_001`), race-safe `AVPlayer` fallback orchestration, and explicit root dependency
injection (`AppDI`).

![Platform](https://img.shields.io/badge/Platform-iOS%2017.0%2B-blue)
![Swift](https://img.shields.io/badge/Swift-6-orange)
![Toolchain](https://img.shields.io/badge/Xcode-27.1-purple)
![CI](https://img.shields.io/badge/CI-Passing-brightgreen)
![Release](https://img.shields.io/badge/Release-v1.0-blueviolet)
![License](https://img.shields.io/badge/License-MIT-lightgrey)

MyTV browses public IPTV channel directories (`iptv-org`), applies reactive Combine filtering, multi-criteria sorting,
and grouping (`name`, `country`, `category`), persists account-scoped favorites across relaunches, resolves live stream
candidates into `AVPlayer`, and degrades gracefully when offline or rate-limited (`en`, `fr`, `ar` with RTL and Dynamic
Type support).

**Full technical guide:** [product flows, Clean Architecture + MVVM, file ownership, SPM responsibilities, SSO, and
Showcase evidence](Docs/TechnicalOverview.md).

---

## 1. Quick Demo / Showcase Launch

MyTV ships a dedicated **`myTV Showcase`** Xcode scheme
(`myTV.xcodeproj/xcshareddata/xcschemes/myTV Showcase.xcscheme`) that launches directly into a credential-free offline
fixture catalog without requiring network access, Supabase credentials, or manual setup.

### Launch from Xcode
1. Ensure submodules are initialized (`git submodule update --init --recursive`) and open `myTV.xcodeproj` in
   **Xcode 27.1**.
2. Select the **`myTV Showcase`** scheme and an **iPhone 11 (iOS 27.0)** simulator.
3. Run (`Cmd+R`). The scheme passes `-Showcase`, which activates `AppRuntime.isShowcaseLaunch` in
   [`myTV/Developer/AppRuntime.swift`](myTV/Developer/AppRuntime.swift), bypasses the debug launch settings screen in
   [`myTV/App/TVLaunchView.swift`](myTV/App/TVLaunchView.swift), and mounts
   [`ShowcaseBadgeView`](myTV/Developer/Components/ShowcaseBadgeView.swift).

### Launch from Terminal (`iPhone 11`, `iOS 27.0`)
```bash
export DEVELOPER_DIR="/Applications/Xcode 27.1.app/Contents/Developer"

# 1. Initialize offline developer fixtures in Submodules/AppStubData
git submodule update --init --recursive

# 2. Boot the pinned simulator and build the Showcase scheme
#    (Copy Debug fixture resources build phase stages mytv-developer-catalog.json)
xcrun simctl boot "iPhone 11" || true
xcrun xcodebuild build \
  -project myTV.xcodeproj \
  -scheme "myTV Showcase" \
  -destination "platform=iOS Simulator,name=iPhone 11,OS=27.0" \
  -derivedDataPath /tmp/MyTVShowcaseDerived \
  -onlyUsePackageVersionsFromResolvedFile \
  -disableAutomaticPackageResolution \
  -scmProvider system CODE_SIGNING_ALLOWED=NO

# 3. Install and launch directly into Showcase mode
xcrun simctl install "iPhone 11" \
  /tmp/MyTVShowcaseDerived/Build/Products/Debug-iphonesimulator/myTV.app
xcrun simctl launch "iPhone 11" com.anurag.myTV -Showcase
```

### What the Showcase Tour Covers
- **Curated Channel Directory & Reactive Filters**: Search, group by `Name` / `Country` / `Category`, toggle
  availability filtering, and switch between `List` and `Grid` layouts backed by `DeveloperStubRepository` and
  `mytv-developer-catalog.json`.
- **Stream Resolution & Playback Fallback**: Open a channel's [`StreamListView`](myTV/Presentation/Screens/StreamList/StreamListView.swift)
  to inspect candidate streams and exercise `StreamListViewModel` playback lifecycle and `HapticFeedbackKit` feedback.
- **Account-Scoped Favorites**: Toggle and persist favorite channels in `FavoriteChannelStore` (`favoriteChannelIDs.owners.v1`)
  independently of catalog cache purges.
- **Runtime Diagnostics (Debug-Only)**: Tap the Showcase banner (`ShowcaseBadgeView`) or shake the simulator to open
  [`DeveloperSettingsView`](myTV/Developer/DeveloperSettingsView.swift) and switch scenarios (`showcase`, `success`,
  `empty`, `offline`), inspect/purge `ChannelDiskCache`, toggle `AuthKit` or redacted HTTP logs, or switch appearance.

> **Release Binary Stripping Guarantee**: All Showcase hooks, `DeveloperSettingsView`, `DeveloperStubRepository`,
> `DeveloperFixtures`, and `developer.*` preference keys are compiled under `#if DEBUG` and verified absent from
> Release builds by [`Scripts/check_release_fixtures.py`](Scripts/check_release_fixtures.py),
> [`Scripts/verify-snapshot-boundary.py`](Scripts/verify-snapshot-boundary.py), and
> [`Scripts/release-candidate.sh`](Scripts/release-candidate.sh).

---

## 2. Architecture & Folder Structure

MyTV enforces **Clean Architecture + MVVM** with unidirectional dependencies and a single composition root (`AppDI`):

```mermaid
flowchart TD
    App["myTVApp / TVLaunchView<br/>(App Entry & Launch Gate)"] --> DI["AppDI<br/>(Explicit Composition Root)"]
    DI --> Pres["Presentation Layer<br/>(Screens, Components, Controls, ViewModels)"]

    subgraph PresentationLayer ["Presentation Layer (myTV/Presentation/)"]
        Screens["Screens: ChannelList, StreamList,<br/>StreamPlayerView, AboutView"]
        ViewModels["ViewModels: ChannelList, StreamList,<br/>About, MultiSelect, Appearance, State/Banner"]
        Shared["Shared: HapticServiceImpl (HapticFeedbackKit),<br/>ImageLoader, DefaultImageCache, Display Helpers"]
    end

    subgraph DomainLayer ["Domain Layer (myTV/Domain/)"]
        Entities["Entities: Channel, Stream,<br/>Category, ChannelFilterOptions"]
        UseCases["UseCases: FetchChannels, FetchStreamsForChannel,<br/>FilterChannels (+Helpers/+Grouping), ManageChannelCache"]
        Protocols["Contracts: ChannelRepository, FavoriteChannelStoring,<br/>HapticService, ReachabilityService"]
    end

    subgraph DataLayer ["Data Layer (myTV/Data/)"]
        Repos["Repositories: ChannelRepositoryImpl<br/>(Concurrent Fetch, Logo Ranking & Stale Fallback)"]
        Net["Network: IPTVAPIServiceImpl, CommonNetworkingHTTPClient,<br/>M3UParser, ReachabilityServiceImpl, DTOs & Mappers"]
        Cache["Cache & Stores: ChannelDiskCache (.atomic),<br/>FavoriteChannelStore (Owner-Scoped UserDefaults)"]
    end

    Pres --> PresentationLayer
    PresentationLayer --> DomainLayer
    Repos --> Protocols
    Net --> Protocols
    DataLayer --> DomainLayer
```

### Live Source Layout
- **`myTV/App/`**: Entry point (`myTVApp.swift`), launch & `#if DEBUG` Showcase/Auth gate (`TVLaunchView.swift`), and
  explicit composition root (`AppDI.swift`).
- **`myTV/Domain/`**: Pure Foundation business contracts (`Entities/`, `Repositories/`, `Services/`, `UseCases/`). Zero
  `SwiftUI` or `UIKit` imports.
- **`myTV/Data/`**: Concrete implementations (`Repositories/ChannelRepositoryImpl.swift`, `Cache/ChannelDiskCache.swift`,
  `Cache/FavoriteChannelStore.swift`, `Mappers/`, `Network/` with `CommonNetworkingHTTPClient`, `IPTVAPIService`,
  `M3UParser`, `ReachabilityServiceImpl`, and DTOs).
- **`myTV/Presentation/`**: Decomposed SwiftUI screens (`Screens/ChannelList/`, `Screens/StreamList/`,
  `Screens/StreamPlayerView/`, `Screens/AboutView/`), atomic components (`Components/`, `Controls/`), `@MainActor`
  ViewModels, and shared UI adapters (`Shared/Haptic/HapticServiceImpl.swift`, `Shared/ImageCaching/`). Uses Swift
  KeyPath syntax (`\.property`) for `DesignTokensKit` and `LocalizationKit`.
- **`myTV/Developer/`**: `#if DEBUG`-isolated runtime overrides (`AppRuntime.swift`, `DeveloperStubRepository`),
  `DeveloperSettingsView.swift`, and decomposed subviews under `myTV/Developer/Components/`.
- **`myTV/Configuration/`**: Build-time Supabase configuration (`Config.xcconfig`, `Secrets.xcconfig.template`, gitignored
  `Secrets.xcconfig`) resolved into [`myTV/Info.plist`](myTV/Info.plist) via `$(SUPABASE_URL)` and
  `$(SUPABASE_PUBLISHABLE_KEY)`.

---

## 3. Shared SPM Package Integration

MyTV pins **9 remote Swift Packages** in [`Scripts/dependencies.json`](Scripts/dependencies.json) (17 total resolved
entries including transitive dependencies in `Package.resolved`) plus the `Submodules/AppStubData` test/debug fixture
submodule — **10 shared SPMs** in total:

| Package | Pinned Version | Integration Role | Host Ingestion Seam |
| :--- | :---: | :--- | :--- |
| **`DesignTokensKit`** | `1.27.0` | Brand palette (`.myTV`), KeyPath spacing, typography, SF Symbols | `myTV/App/myTVApp.swift`, `myTV/Presentation/` |
| **`UIComponentsKit`** | `1.13.0` | `ComponentTheme`, `CatalogTile`, `CatalogLayoutMenu`, `EmptyStateMessageView`, `LoadingOverlayView` | `myTV/App/myTVApp.swift`, `myTV/Presentation/` |
| **`AuthKit`** (`AuthKit`, `AuthKitUI`, `AuthKitSupabase`) | `0.29.1` | `SessionManager`, `AppAuthGate`, `UserSettingsSheet`, `SupabaseBackendFactory` | `myTV/App/TVLaunchView.swift`, `myTV/App/AppDI.swift` |
| **`FoundationKit`** | `0.3.0` | `UnifiedLogger`, `AppClock` / `SystemClock`, `MainQueueDispatcher`, `ByteCountFormatterFactory` | `myTV/App/AppDI.swift`, `myTV/Data/Cache/ChannelDiskCache.swift` |
| **`LocalizationKit`** | `0.13.0` | KeyPath-driven `MyTVStrings` & `CommonStrings`, `LocalizationController` (`en`, `fr`, `ar`) | `myTV/App/TVLaunchView.swift`, `myTV/Presentation/` |
| **`CommonNetworkingKit`** (`commonnetworking`) | `2.1.0` | `HTTPClient` transport, redacting `HTTPLogger`, `DefaultImageDataLoading` | `myTV/Data/Network/Client/HTTPClient.swift`, `AppDI.swift` |
| **`DeveloperProfileKit`** | `1.6.1` | `DeveloperProfileView`, developer attribution, and portfolio links | `myTV/Presentation/Screens/AboutView/AboutView.swift` |
| **`HapticFeedbackKit`** | `2.0.0` | Shared Swift 6 haptic generator backend wrapped with Reduce Motion & `AppRuntime` gating | `myTV/Presentation/Shared/Haptic/HapticServiceImpl.swift` |
| **`SnapshotTestKit`** | `1.1.0` | Tri-mode visual regression baselines (`light`, `dark`, `accessibility`) | `myTVSnapshotTests/` *(test target only)* |
| **`AppStubData`** | Submodule (`1.1.0`) | Offline catalog JSON (`mytv-developer-catalog.json`) | `Scripts/copy-developer-fixtures.sh` *(Debug/Test only)* |

---

## 4. Scripts, Tooling & Automation Catalog

All developer scripts, verification guards, and test runners live under `Scripts/` and `TestSupport/`:

| Script | Purpose & Scope | Execution Command |
| :--- | :--- | :--- |
| `Scripts/bootstrap.sh` | Verifies submodules & pins, resolves packages from lockfile, builds Debug simulator app | `bash Scripts/bootstrap.sh` |
| `Scripts/lint.sh` | Runs pinned SwiftLint (`0.65.1`, `--strict`) across `129` Swift files | `bash Scripts/lint.sh` |
| `Scripts/check_architecture_metrics.py` | Enforces file/type line budgets, `<= 120` char code lines, and zero trailing whitespace | `python3 Scripts/check_architecture_metrics.py --strict` |
| `Scripts/check_design_tokens.py` | Audits app source for raw colors, dimensions, spacing, opacity, or padding literals | `python3 Scripts/check_design_tokens.py` |
| `Scripts/verify_pins.py` | Validates exact versions and commit SHAs between `dependencies.json` and `Package.resolved` | `python3 Scripts/verify_pins.py` |
| `Scripts/verify-submodules.py` | Verifies `Submodules/AppStubData` matches its pinned commit | `python3 Scripts/verify-submodules.py` |
| `Scripts/verify-snapshot-boundary.py` | Enforces test-only `SnapshotTestKit` linkage (and Release binary exclusion when passed binary) | `python3 Scripts/verify-snapshot-boundary.py` |
| `Scripts/check_release_fixtures.py` | Confirms `DeveloperFixtures`, `mytv-developer-catalog.json`, and `DeveloperStubRepository` are absent from Release | `python3 Scripts/check_release_fixtures.py <binary>` |
| `Scripts/check_coverage.py` | Computes `xccov` Domain/Data (`>= 85%`) & ViewModel (`>= 80%`) coverage from `.xcresult` | `python3 Scripts/check_coverage.py <xcresult> --governance` |
| `Scripts/test-fast.sh` | Runs pin/token/fixture/adapter checks + fast XCTest unit suite + coverage gate | `bash Scripts/test-fast.sh` |
| `Scripts/test-smoke.sh` | Runs UI smoke suite (`CompleteJourneyTests`, `AccessibilityJourneyTests`, `LocalizationAndRTLJourneyTests`) | `bash Scripts/test-smoke.sh` |
| `Scripts/test-snapshots.sh` | Runs tri-mode visual regression suite on pinned `iPhone 11 (iOS 27.0)` | `bash Scripts/test-snapshots.sh` |
| `Scripts/test-performance.sh` | Runs `PerformanceTests` throughput benchmarks on simulator | `bash Scripts/test-performance.sh` |
| `Scripts/test-integration.sh` | Runs persistence, offline cache, playback race, availability, Auth/RLS & incident suites | `bash Scripts/test-integration.sh` |
| `Scripts/test-all-lanes.sh` | Runs Fast, Integration, UI Smoke, and Performance lanes sequentially | `bash Scripts/test-all-lanes.sh` |
| `Scripts/release-candidate.sh` | Executes full governance audit, unsigned Release build, boundary checks, and RC manifest export | `bash Scripts/release-candidate.sh` |
| `Scripts/rehearse-rollback.sh` | Validates rollback target ref (`HEAD~1` or tag) inside a detached temporary `git worktree` | `bash Scripts/rehearse-rollback.sh HEAD~1` |
| `TestSupport/run-*.py` & `check-actor-boundary.sh` | Standalone adapter, developer runtime, availability, favorites, playback & DTO actor-boundary probes | `python3 TestSupport/run-playback-tests.py` |

---

## 5. Verified Quality Gates, Test Lanes & Baselines

All lanes are verified on `platform=iOS Simulator,name=iPhone 11,OS=27.0` using **Xcode 27.1**:

| Lane / Gate | Command | Observed Result | Threshold / Budget |
| :--- | :--- | :--- | :--- |
| **SwiftLint (Strict)** | `bash Scripts/lint.sh` | **0 violations, 0 serious** (`129` files) | 0 errors, 0 warnings (`0.65.1`) |
| **Architecture Sizing** | `python3 Scripts/check_architecture_metrics.py --strict` | **0 violations** | Views `<= 100`, Components `<= 70`, VMs `<= 200`, UseCases `<= 50` |
| **Design Tokens** | `python3 Scripts/check_design_tokens.py` | **0 violations** | 100% KeyPath token compliance |
| **Pins & Submodules** | `python3 Scripts/verify_pins.py && python3 Scripts/verify-submodules.py` | **Pass** (`17` pins) | Exact SHA match with `Scripts/dependencies.json` |
| **Fast Lane** | `bash Scripts/test-fast.sh` | **69/69 passed** | Domain/Data **`88.39%`** (`>= 85%`), ViewModels **`85.19%`** (`>= 80%`) |
| **UI Smoke Lane** | `bash Scripts/test-smoke.sh` | **12/12 passed** | End-to-end journey, accessibility, RTL flows |
| **Snapshot Lane** | `bash Scripts/test-snapshots.sh` | **21/21 executed** (`6` device-skipped) | **78** component/screen baselines (+ **3** `iOS-27.0` dynamic-type PNGs) |
| **Performance Lane** | `bash Scripts/test-performance.sh` | **4/4 passed** (`1.215s`) | `PerformanceTests` + `OSSignposter` intervals |
| **Integration Lane** | `bash Scripts/test-integration.sh` | **46/46 passed** | Includes 4 `IncidentRehearsalTests`, caches, playback races & RLS |
| **Release Candidate** | `bash Scripts/release-candidate.sh` | **8/8 RC gates passed** | Unsigned Simulator RC + `MyTV_RC_Manifest.json` |
| **Rollback Rehearsal** | `bash Scripts/rehearse-rollback.sh HEAD~1` | **Pass** | Non-destructive detached worktree pin & token audit |

### Continuous Integration (`.github/workflows/ci.yml`)
```mermaid
flowchart LR
    Lint["1. SwiftLint Strict<br/>(0.65.1)"] --> Probes["2. Pins, Submodules<br/>Tokens & Probes"]
    Probes --> Fast["3. Fast & Smoke Lanes<br/>(69 Fast / 12 Smoke)"]
    Fast --> Snap["4. Snapshot Lane<br/>(21 Executed / 81 PNGs)"]
    Snap --> Deep["5. Integration & Perf<br/>(46 Int / 4 Perf on main)"]
    Deep --> Release["6. Release Sanitization<br/>(Boundary & Fixture Guards)"]
```

---

## 6. Performance, Release Candidate, Rollback & Incident Readiness

- **Performance Instrumentation & Baselines**: [`Docs/PerformanceBaselines.md`](Docs/PerformanceBaselines.md) documents
  `OSSignposter` intervals (`com.mytv.app` / `Repository` -> `fetchChannels`, `com.mytv.cache` / `DiskCache` -> `save`,
  `load`, `com.mytv.parser` / `M3UParser` -> `parse`) and the 4 simulator benchmarks in
  [`myTVTests/PerformanceTests.swift`](myTVTests/PerformanceTests.swift).
- **Release Candidate Pipeline**: [`Docs/ReleaseCandidate.md`](Docs/ReleaseCandidate.md) &
  [`Scripts/release-candidate.sh`](Scripts/release-candidate.sh) build an unsigned `Release` simulator binary, enforce
  [`Scripts/verify-snapshot-boundary.py`](Scripts/verify-snapshot-boundary.py) and
  [`Scripts/check_release_fixtures.py`](Scripts/check_release_fixtures.py), verify `DeveloperSettingsView` /
  `DeveloperStubRepository` symbol stripping and `Info.plist` macro expansion (`AUTHKIT_ENABLED = false`), and emit
  `MyTV_RC_Manifest.json`.
- **Non-Destructive Rollback Rehearsal**: [`Scripts/rehearse-rollback.sh`](Scripts/rehearse-rollback.sh) validates prior
  commits or tags inside an isolated detached `git worktree` without mutating the active checkout.
- **Incident Response Runbook**: [`Docs/Runbooks/IncidentRunbook.md`](Docs/Runbooks/IncidentRunbook.md) documents
  privacy-safe `UnifiedLogger` / Debug-only `HTTPLogger` diagnostics and recovery procedures verified by
  [`myTVTests/IncidentRehearsalTests.swift`](myTVTests/IncidentRehearsalTests.swift).

> **Hardware & Credential Boundaries**: Physical-device Instruments profiling (real-device `Time Profiler`, thermal
> state, energy/battery impact, and `MetricKit` field telemetry for `IOS-28`), Apple Distribution code signing,
> provisioning profiles, App Store Connect / TestFlight external distribution (`IOS-29`, `IOS-30`), and Apple Developer
> Sign in with Apple key provisioning (`ADR_002`) are **hardware/credential-blocked** in local/CI simulator environments
> and documented explicitly in [`Docs/PerformanceBaselines.md`](Docs/PerformanceBaselines.md) and
> [`Docs/ReleaseCandidate.md`](Docs/ReleaseCandidate.md).

---

## 7. Local Setup

### Prerequisites
- macOS with **Xcode 27.1** (`/Applications/Xcode 27.1.app/Contents/Developer`).
- Python 3.10+ on `PATH`.
- **iPhone 11** (`iOS 27.0`) Simulator runtime installed.

### Setup & Verification Commands
```bash
git clone https://github.com/Anurag-Chourasia/myTV.git
cd myTV

# Optional: copy template if supplying custom local Supabase overrides
cp myTV/Configuration/Secrets.xcconfig.template myTV/Configuration/Secrets.xcconfig

export DEVELOPER_DIR="/Applications/Xcode 27.1.app/Contents/Developer"
bash Scripts/bootstrap.sh
bash Scripts/lint.sh
python3 Scripts/check_architecture_metrics.py --strict
bash Scripts/test-all-lanes.sh
```

---

## 8. Engineering Documentation Index

- **Complete Product & Architecture Guide**: [`Docs/TechnicalOverview.md`](Docs/TechnicalOverview.md) — feature
  flows, Clean Architecture + MVVM, file scope, SPM boundaries, SSO, and Showcase evidence.
- **Architecture & Audit**: [`ARCHITECTURE_AUDIT_REPORT.md`](ARCHITECTURE_AUDIT_REPORT.md) |
  [`Docs/ComponentDesign.md`](Docs/ComponentDesign.md) | [`Docs/SwiftLint.md`](Docs/SwiftLint.md) |
  [`Docs/TestLanes.md`](Docs/TestLanes.md) | [`Docs/ProductBrief.md`](Docs/ProductBrief.md)
- **Architecture Decision Records (ADRs)**:
  - [`Docs/ADR_001_Offline_Stale_Cache_Behavior.md`](Docs/ADR_001_Offline_Stale_Cache_Behavior.md)
  - [`Docs/ADR_002_Social_Login_Distribution_Readiness.md`](Docs/ADR_002_Social_Login_Distribution_Readiness.md)
  - [`Docs/ADR_003_Backend_Environments_and_Cross_User_Authorization.md`](Docs/ADR_003_Backend_Environments_and_Cross_User_Authorization.md)
- **Engineering Case Studies**:
  - [`Docs/CaseStudies/CaseStudy_01_CleanArchitecture_Sizing_and_HapticFeedbackKit.md`](Docs/CaseStudies/CaseStudy_01_CleanArchitecture_Sizing_and_HapticFeedbackKit.md)
  - [`Docs/CaseStudies/CaseStudy_02_Offline_Playback_Lifecycle_and_Performance.md`](Docs/CaseStudies/CaseStudy_02_Offline_Playback_Lifecycle_and_Performance.md)
  - [`Docs/CaseStudies/CaseStudy_03_Release_RC_Rollback_and_Incident_Readiness.md`](Docs/CaseStudies/CaseStudy_03_Release_RC_Rollback_and_Incident_Readiness.md)
- **Identity, Privacy & Operations**: [`Docs/AuthIntegration.md`](Docs/AuthIntegration.md) |
  [`Docs/AuthBranding.md`](Docs/AuthBranding.md) | [`Docs/PrivacyInventory.md`](Docs/PrivacyInventory.md) |
  [`Docs/PerformanceBaselines.md`](Docs/PerformanceBaselines.md) |
  [`Docs/ReleaseCandidate.md`](Docs/ReleaseCandidate.md) |
  [`Docs/Runbooks/IncidentRunbook.md`](Docs/Runbooks/IncidentRunbook.md)

---

## 9. Future Roadmap

### Engineering & Release Readiness
- **App Store Distribution & Sign in with Apple (`ADR_002`, `IOS-29`, `IOS-30`)**: Provision Apple Distribution certificates, configure Sign in with Apple Services ID / `.p8` key in Supabase, and enable `AUTHKIT_ENABLED` for Release builds.
- **Physical-Device Instruments Profiling (`IOS-28`)**: Capture thermal, battery, and ProMotion frame-pacing baselines for concurrent `AVPlayer` playback on physical iPhone hardware.
- **Expanded Showcase Media**: Add multi-flow recordings covering Filter/Sort, Live Stream Playback, Cross-App SSO, and Staged Password Change under `Docs/Media/`.

### Product & Feature Roadmap
- **Picture-in-Picture (PiP) & Background Audio**: Add `AVPictureInPictureController` support and audio-session background playback continuity for live streams.
- **Channel Health & Latency Indicators**: Pre-flight stream reachability badges so users can see stream availability before launching the player.
- **Cloud-Synced Favorites**: Sync `FavoriteChannelStore` across devices via Supabase alongside `AuthKit` profile metadata.

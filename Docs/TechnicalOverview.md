# MyTV: Product and Architecture Guide

## Product scope

MyTV is an IPTV catalogue and playback app. It helps a viewer discover public
channels, inspect available streams, play them, and keep a personal favorites
list. The current showcase runs from local fixtures, so the demo does not need
network access or Supabase credentials.

## User journeys

### Browse and play a channel

```mermaid
flowchart TD
    Launch[myTVApp] --> Gate[TVLaunchView]
    Gate -->|Showcase| Fixture[DeveloperStubRepository]
    Gate -->|Auth enabled| Auth[AuthKitUI AppAuthGate]
    Gate -->|Guest mode| Home[ChannelListView]
    Auth -->|Session ready| Home
    Fixture --> Home
    Home --> Query[Search, filter, group, sort, list or grid]
    Query --> VM[ChannelListViewModel]
    VM --> UseCase[FetchChannelsUseCase]
    UseCase --> Contract[ChannelRepository]
    Contract --> Impl[ChannelRepositoryImpl]
    Impl --> Fetch[HTTP catalog, logos and stream availability]
    Fetch --> Cache[ChannelDiskCache]
    Cache --> Home
    Home --> Select[Select a channel]
    Select --> Streams[StreamListViewModel]
    Streams --> Candidates[Fetch and rank stream candidates]
    Candidates --> Player[StreamPlayerView with AVPlayer]
    Player -->|Playback failure| Retry[Try the next candidate]
    Retry -->|No candidates remain| Error[Show recoverable playback state]
```

The catalogue supports search, country/category grouping, availability filters,
sort order and list/grid layout. A channel can expose multiple stream
candidates. The playback ViewModel advances through candidates after a failure
and ignores callbacks from an obsolete playback session.

### Favorites, offline behavior and settings

- Favorites persist across launches and are scoped to the authenticated owner;
  a guest namespace keeps unauthenticated favorites separate.
- The catalogue cache is written atomically. If a request fails, the repository
  can return the last successful catalogue with an offline/stale state.
- About and settings expose appearance, language, accessibility, support and
  developer attribution. Debug builds also expose fixture and diagnostics
  controls.

### Authentication and cross-app SSO

```mermaid
sequenceDiagram
    participant A as Calling host app
    participant K as AuthKit / AuthKitUI
    participant R as Target app router
    participant S as Auth backend
    A->>K: Begin sign-in or authorize request
    K->>R: Open target URL with caller, callback, nonce and state
    R->>R: Validate scheme, host, path, caller, nonce and state
    R->>S: Authenticate only after validation
    S-->>R: Auth result
    R->>K: Return callback carrying matching request state
    K->>A: Deliver the callback to the pending request
    R-->>A: unavailable callback if target auth is disabled
```

Each app routes incoming URLs through its own `AppDeepLinkRouter`; AuthKit
owns shared session and request contracts. Supabase SDK types stay behind
`AuthKitSupabase`. Invalid, stale or unsolicited callbacks do not become
authenticated sessions.

## Architecture and dependency direction

```mermaid
flowchart LR
    Entry[myTVApp / TVLaunchView] --> DI[AppDI composition root]
    DI --> View[SwiftUI screen]
    View --> VM[Screen ViewModel]
    VM --> UC[Domain use case]
    UC --> Port[Domain repository protocol]
    Port -. implemented by .-> Repo[Data repository]
    Repo --> Net[CommonNetworkingKit]
    Repo --> Store[ChannelDiskCache / favorites]
    Repo --> Map[DTO to Domain mapper]
    Map --> VM
    VM --> View
    View --> Tokens[DesignTokensKit / LocalizationKit / UIComponentsKit]
    DI --> Auth[AuthKit products]
```

The Domain layer owns rules and contracts. Data implements those contracts.
Presentation observes ViewModels and calls use cases; it does not call the
network or concrete repositories. `AppDI` is the composition root that creates
concrete services and injects their abstractions.

## File ownership

| Scope | Responsibility | Representative files |
| --- | --- | --- |
| App | App entry, launch gate, DI and URL routing | `myTV/App/myTVApp.swift`, `TVLaunchView.swift`, `AppDI.swift`, `AppDeepLinkRouter.swift` |
| Domain | Entities, repository/service contracts and single-action use cases | `myTV/Domain/Entities/`, `Repositories/`, `Services/`, `UseCases/` |
| Data | HTTP adapters, DTOs, mapping, cache and repository implementations | `myTV/Data/Network/`, `Mappers/`, `Cache/`, `Repositories/ChannelRepositoryImpl.swift` |
| Presentation | Screens, ViewModels, controls and small UI adapters | `myTV/Presentation/Screens/`, `Components/`, `Controls/`, `Shared/` |
| Playback | Stream selection and AVPlayer lifecycle/recovery | `StreamListViewModel+Playback.swift`, `StreamPlayerView/` |
| Developer | Debug-only fixture scenarios and diagnostics | `myTV/Developer/AppRuntime.swift`, `DeveloperSettingsView.swift` |
| Build configuration | Environment configuration and secret templates | `myTV/Configuration/` |
| Quality gates | Lint, sizing, token, pin, release and test scripts | `Scripts/`, `myTVTests/`, `myTVSnapshotTests/`, `TestSupport/` |

The size budget keeps each file focused: Views own layout and bindings;
ViewModels own screen state and user actions; use cases own one business action;
repositories coordinate transport, cache and mapping. Tests and fixture support
do not ship in Release.

## Shared package contracts

Package versions are read from `Scripts/dependencies.json` and
`Package.resolved`.

| Package | Responsibility in MyTV |
| --- | --- |
| AuthKit | Public auth/session contracts and models |
| AuthKitUI | Auth gate and account/settings presentation |
| AuthKitSupabase | Private Supabase adapter and backend factory |
| CommonNetworkingKit | HTTP transport, status mapping, redacted logging and image loading |
| FoundationKit | Logging, clocks, main-queue dispatch and formatting utilities |
| DesignTokensKit | MyTV palette, semantic spacing, typography and KeyPath styling |
| LocalizationKit | Typed localized strings and locale/RTL support |
| UIComponentsKit | Shared cards, menus, loading and empty-state components |
| DeveloperProfileKit | In-app developer attribution and profile links |
| HapticFeedbackKit | Shared haptic engine behind the Domain haptic contract |
| SnapshotTestKit | Snapshot assertions in the test target only |
| AppStubData | Offline fixtures for Debug and tests only |

The host wires these products at the app boundary. Feature code consumes
protocols and semantic UI APIs; it does not construct SDK clients or duplicate
shared components.

## Verification and evidence

- Current SSO branch: focused routing tests passed 8/8; workflow
  [48075741732](https://github.com/Anurag-Chourasia/myTV/actions/runs/48075741732)
  passed SwiftLint and build-and-test on the reviewed head.
- Physical device: signed Debug build installed on iPhone 16
  (`00008140-001C218401DA801C`), bundle `com.anurag.myTV`.
- Showcase media below was captured from the iPhone 11 simulator on iOS 27.0,
  using offline fixture data. It is not a recording from the physical iPhone.

![MyTV channel catalogue in Showcase mode](Media/mytv-showcase-iphone11-ios27.png)

[View the short Showcase recording](Media/mytv-showcase-iphone11-ios27.mp4)

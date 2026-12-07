# Case Study 02: Offline Stale-Cache Fallback, Playback Lifecycle Safety, and Simulator Performance Baselines

**Scope**: `MyTV` (`myTV/Data/Repositories/ChannelRepositoryImpl.swift`, `myTV/Data/Cache/`,
`myTV/Data/Network/Parsers/M3UParser.swift`, `myTV/Presentation/Screens/StreamList/`,
`myTV/Presentation/Shared/ImageCaching/ImageLoader.swift`)<br>
**Tickets**: `iOS-107`, `iOS-110` (`IOS-28`)

---

## 1. Engineering Problem
Live IPTV playback and multi-endpoint catalog aggregation introduce three distinct reliability hazards:
1. **Offline & Partial API Failures**: Live `.m3u8` stream URLs carry ephemeral tokens and cannot be cached offline, yet
   cold launching on subway/airplane connectivity or during upstream `5xx` outages must preserve channel browsing and
   user favorites without falsely labeling channels as permanently dead (`hasStreams == false`).
2. **`AVPlayer` Stale-Callback Races**: Switching streams, dismissing the player, or hitting a delayed `readyToPlay` /
   `failed` KVO callback from a superseded `AVPlayerItem` can hijack the active player UI or mutate state out of order.
3. **Unmeasured Throughput Regressions**: Parsing 1,000-entry M3U playlists, serializing/decoding `ChannelDTO` JSON on
   disk, and filtering/grouping large catalogs need `OSSignposter` intervals and repeatable simulator benchmarks.

---

## 2. Technical Implementation

### 2.1 Truthful Offline Stale-Cache Fallback (`ADR_001`)
- [`ChannelRepositoryImpl`](../../myTV/Data/Repositories/ChannelRepositoryImpl.swift) fetches `channels`, `logos`, and
  `streams` concurrently via `async let`. On success, it saves `ChannelDTO` entries to
  [`ChannelDiskCache`](../../myTV/Data/Cache/ChannelDiskCache.swift) (`Library/Caches/channels_cache.json`) using
  `.atomic` writes.
- When `availableStreamChannelIDs()` fails (non-cancellation error), it returns `nil` rather than `[]` so channels retain
  tri-state `hasStreams: nil` ("unknown") rather than disappearing under the "hide unavailable" filter.
- When `fetchChannels()` catches a non-cancellation transport error and `ChannelDiskCache.load()` succeeds, it returns
  the cached catalog (`logoMap: [:]`, `availableIDs: nil`), letting `ChannelListViewModel` show `OfflineBanner` while
  [`FavoriteChannelStore`](../../myTV/Data/Cache/FavoriteChannelStore.swift) preserves account-scoped favorites
  (`favoriteChannelIDs.owners.v1`) independently of `clearCache()`.

### 2.2 Session-Tokenized `AVPlayer` Lifecycle & Injected `ImageLoader`
- [`StreamListViewModel+Playback.swift`](../../myTV/Presentation/Screens/StreamList/StreamListViewModel+Playback.swift)
  assigns a fresh `sessionID = UUID()` on every `playWithFallback(...)` and `teardown()` call. KVO (`item.observe(\.status)`)
  and `AVPlayerItemFailedToPlayToEndTime` observers assert `self.isAttemptingPlayback`, `self.sessionID == targetSession`,
  and `self.player?.currentItem === item` on `@MainActor` before advancing `currentStreamIndex` or presenting playback.
- [`StreamListViewModel+Lifecycle.swift`](../../myTV/Presentation/Screens/StreamList/StreamListViewModel+Lifecycle.swift)
  handles `AVAudioSession.interruptionNotification`, `AVAudioSession.routeChangeNotification` (`.oldDeviceUnavailable`),
  and `UIApplication.didEnterBackgroundNotification`, pausing active playback cleanly.
- [`ImageLoader`](../../myTV/Presentation/Shared/ImageCaching/ImageLoader.swift) accepts injected `ImageCache`
  ([`DefaultImageCache`](../../myTV/Presentation/Shared/ImageCaching/DefaultImageCache.swift), `NSCache` `countLimit = 300`)
  and `ImageDataLoading` transport, checking `Task.isCancelled` before updating `@Published` UI state.

### 2.3 `OSSignposter` Instrumentation & Simulator Benchmarks (`IOS-28`)
Three `OSSignposter` points of interest capture timing intervals across Data and Parser layers:
- `com.mytv.app` / `Repository`: `fetchChannels` (`ChannelRepositoryImpl.swift`)
- `com.mytv.cache` / `DiskCache`: `save`, `load` (`ChannelDiskCache.swift`)
- `com.mytv.parser` / `M3UParser`: `parse` (`M3UParser.swift`)

---

## 3. Verified Simulator Baselines (`iPhone 11, iOS 27.0`, Xcode 27.1)
Executed via `bash Scripts/test-performance.sh`
([`myTVTests/PerformanceTests.swift`](../../myTVTests/PerformanceTests.swift) — **4/4 passed in `1.215s`**, lane `9s`):

| Benchmark | Workload | Observed Mean (XCTest) | Test Duration |
| :--- | :--- | :--- | :--- |
| `testM3UPlaylistParsingThroughput` | Parse 1,000 `#EXTINF` M3U entries | **`0.010s`** (`9.72ms` mean, RSD `1.205%`) | `0.350s` |
| `testChannelDiskCacheThroughput` | Save + load 200 `ChannelDTO` JSON entries | **`0.002s`** (`2.16ms` mean, RSD `32.912%`) | `0.323s` |
| `testFavoriteStoreQueryThroughput` | Load 500 favorite channel IDs | **`0.000s`** (`0.18ms` mean, RSD `91.745%`) | `0.257s` |
| `testChannelFilterAndGroupingThroughput` | Filter + category-group 1,000 `Channel` items | **`0.003s`** (`3.23ms` mean, RSD `30.971%`) | `0.286s` |

### Hardware-Blocked Scope
Physical-device Instruments profiling (`Time Profiler`, thermal throttling, Energy Gauge / battery drain) and `MetricKit`
field telemetry cannot execute on iOS Simulator and remain explicitly flagged as hardware-blocked in
[`Docs/PerformanceBaselines.md`](../PerformanceBaselines.md).

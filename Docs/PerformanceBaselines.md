# MyTV Performance Baselines (`IOS-28`)

**Runtime**: iOS Simulator (`iPhone 11`, `iOS 27.0`), `Xcode 27.1`
**Command**: `bash Scripts/test-performance.sh` (`-only-testing:myTVTests/PerformanceTests`)
**Suite Result**: 4 tests executed, 0 failures (wall-clock lane duration: `9s`, test suite: `1.215s`)

---

## 1. `OSSignposter` Instrumentation Points

| Subsystem | Category | Interval Name | Source File |
| :--- | :--- | :--- | :--- |
| `com.mytv.app` | `Repository` | `fetchChannels` | `myTV/Data/Repositories/ChannelRepositoryImpl.swift` |
| `com.mytv.cache` | `DiskCache` | `save`, `load` | `myTV/Data/Cache/ChannelDiskCache.swift` |
| `com.mytv.parser` | `M3UParser` | `parse` | `myTV/Data/Network/Parsers/M3UParser.swift` |

---

## 2. Observed Simulator Throughput Baselines

| Benchmark | Workload | Mean (XCTest) | Relative Std Dev | 10-Iteration Samples (seconds) | Test Duration |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `testM3UPlaylistParsingThroughput` | Parse 1,000 `#EXTINF` M3U entries | `0.010s` (`9.72ms` mean) | `1.205%` | `0.010043, 0.009673, 0.009686, 0.009656, 0.009693, 0.009685, 0.009686, 0.009684, 0.009788, 0.009592` | `0.350s` |
| `testChannelDiskCacheThroughput` | Save + load 200 `ChannelDTO` JSON entries | `0.002s` (`2.16ms` mean) | `32.912%` | `0.004278, 0.002374, 0.002120, 0.002024, 0.002226, 0.001957, 0.001961, 0.001807, 0.001660, 0.001638` | `0.323s` |
| `testFavoriteStoreQueryThroughput` | Load 500 favorite channel IDs | `0.000s` (`0.18ms` mean) | `91.745%` | `0.000688, 0.000134, 0.000127, 0.000125, 0.000125, 0.000127, 0.000133, 0.000125, 0.000124, 0.000125` | `0.257s` |
| `testChannelFilterAndGroupingThroughput` | Filter + category-group 1,000 `Channel` items | `0.003s` (`3.23ms` mean) | `30.971%` | `0.005415, 0.003704, 0.004052, 0.003567, 0.003635, 0.002132, 0.001871, 0.002728, 0.002693, 0.002535` | `0.286s` |

---

## 3. Environment Scope & Limitations

- All metrics above were measured on an Apple Silicon macOS host running `iPhone 11 (iOS 27.0)` simulator (`Debug` build configuration, `CODE_SIGNING_ALLOWED=NO`).
- Physical iOS hardware Instruments (`Time Profiler`, `OSLog` signposts, thermal/battery/memory profiling) and MetricKit field telemetry cannot run in this environment because physical device provisioning and App Store Connect access are unavailable.

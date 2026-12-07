# MyTV Incident & Operational Runbook (`IOS-31`)

## 1. Telemetry & Diagnostics Architecture

- **Structured Logging (`FoundationKit.UnifiedLogger`)**:
  - Lifecycle subsystem: `com.mytv.app` (`category: "lifecycle"`)
  - Disk cache subsystem: `com.mytv.cache` (`category: "disk"`)
  - All production logs avoid raw tokens, credentials, and personal user identifiers.
- **Privacy-Safe HTTP Logging (`CommonNetworkingKit.HTTPLogger`)**:
  - `CommonNetworkingHTTPClient` enables `HTTPLogger.console` only in `#if DEBUG` when `developer.httpLogs = true` or `HTTP_LOGGING=1`.
  - `HTTPLogger` automatically redacts sensitive headers (`Authorization`, `Proxy-Authorization`, `Cookie`, `Set-Cookie`, `X-API-Key`, `API-Key`), URL credentials/query tokens/fragments, and sensitive JSON body keys.
- **`OSSignposter` Performance Points of Interest (`IOS-28`)**:
  - `com.mytv.app` / `Repository`: `fetchChannels`
  - `com.mytv.cache` / `DiskCache`: `save`, `load`
  - `com.mytv.parser` / `M3UParser`: `parse`

---

## 2. Incident Playbooks

### Playbook A: IPTV Upstream Outage (`5xx` / `429` / Network Offline)
- **Symptoms**: Users see `OfflineBanner` or `EmptyStateMessageView` (`offline` / `retry`) when launching or refreshing channels.
- **Expected Resilience (`ADR_001`)**:
  - `ChannelRepositoryImpl.fetchChannels()` catches non-cancellation transport errors and loads `ChannelDiskCache` (`Library/Caches/channels_cache.json`).
  - Stale cached channels remain browsable with `showOfflineBanner = true`; stream availability defaults to `nil` rather than falsely marking channels unavailable.
  - `FavoriteChannelStore` persists independent of the channel cache.
- **Verification**:
  - Run `IncidentRehearsalTests.testOfflineAndHTTP503FallbackToStaleCachePreservesFavorites` and `OfflineAndStaleCacheTests`.

### Playbook B: Corrupted Disk Cache (`channels_cache.json`)
- **Symptoms**: App relaunches after an interrupted write or truncated JSON payload on disk.
- **Expected Resilience**:
  - `ChannelDiskCache.save(_:)` writes with `.atomic` replacement to minimize partial writes.
  - `ChannelDiskCache.load()` catches `JSONDecoder` failures and safely returns `nil` without crashing.
  - On the next successful `fetchChannels()`, `ChannelDiskCache.save(_:)` overwrites the corrupted file with valid JSON.
- **Verification**:
  - Run `IncidentRehearsalTests.testCorruptedDiskCacheFallsBackSafelyAndRecoversOnNextSave`.

### Playbook C: Auth Session Revocation / Account Switching (`AuthKit`)
- **Symptoms**: User signs out, deletes account, or encounters expired/revoked Supabase session token (`401`).
- **Expected Resilience**:
  - `SessionManager` transitions cleanly to `.unauthenticated` without retaining stale user metadata.
  - `FavoriteChannelStore` scopes keys per `ownerID` (`favoriteChannelIDs.<uuid>`), preventing cross-account favorite leakage.
- **Verification**:
  - Run `IncidentRehearsalTests.testAuthRevocationClearsSessionAndIsolatesScopedFavorites` and `AuthenticationLifecycleTests`.

### Playbook D: Bad Release Rollback (`IOS-30`)
- **Local Rollback Rehearsal**:
  1. Execute `bash Scripts/rehearse-rollback.sh <target-tag-or-sha>` (defaults to `HEAD~1`).
  2. Confirm `verify_pins.py`, `check_design_tokens.py`, and `Package.resolved` validate cleanly inside the detached rehearsal worktree without mutating `main`.
  3. For release candidate verification on the rollback target, run `bash Scripts/release-candidate.sh` inside the checkout.
- **External Distribution Note**:
  - Apple Developer Distribution signing, App Store Connect submission, and TestFlight phased release/halt actions are credential- and account-blocked in this environment and must be executed from an authenticated release operator account.

---

## 3. Release Verification Checklist (`IOS-29`)
1. Run `export DEVELOPER_DIR="/Applications/Xcode 27.1.app/Contents/Developer"`.
2. Run `bash Scripts/release-candidate.sh`.
3. Confirm `$RUNNER_TEMP/MyTV_RC_Manifest.json` (or `/tmp/MyTV_RC_Manifest.json`) reports `"passed"` for all 8 gates (`lint`, `architecture_metrics`, `design_tokens`, `pins_and_submodules`, `snapshot_boundary`, `release_fixtures`, `developer_ui_exclusion`, `info_plist_expansion`).

---

## 4. Observed Simulator Rehearsal Evidence (`iPhone 11`, `iOS 27.0`)
- **Integration + Incident Suite** (`bash Scripts/test-integration.sh`): `46` tests executed (`4` in `IncidentRehearsalTests`), `0` failures (`10s`).
  - `testCorruptedDiskCacheFallsBackSafelyAndRecoversOnNextSave`: passed (`0.005s`)
  - `testOfflineAndHTTP503FallbackToStaleCachePreservesFavorites`: passed (`0.006s`)
  - `testHTTPLoggerScrubsSensitiveHeadersOn429And503Responses`: passed (`0.061s`)
  - `testAuthRevocationClearsSessionAndIsolatesScopedFavorites`: passed (`0.082s`)
- **Rollback Rehearsal** (`bash Scripts/rehearse-rollback.sh HEAD~1`): verified rollback target `4ef1faf2efb02e1184f180aa2d4e53691260c1c6`, `verify_pins.py`, `check_design_tokens.py`, and `17` `Package.resolved` pins inside an isolated detached worktree.

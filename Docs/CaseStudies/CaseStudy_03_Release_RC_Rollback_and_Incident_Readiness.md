# Case Study 03: Deterministic Release Candidate Verification, Non-Destructive Rollback, and Incident Readiness

**Scope**: `MyTV` (`Scripts/release-candidate.sh`, `Scripts/rehearse-rollback.sh`,
`Docs/Runbooks/IncidentRunbook.md`, `myTVTests/IncidentRehearsalTests.swift`)<br>
**Tickets**: `iOS-110` (`IOS-29`, `IOS-30`, `IOS-31`)

---

## 1. Engineering Problem
Production readiness for MyTV requires verifiable guarantees across release sanitization, rollback safety, and incident
recovery:
1. **Zero Debug/Test Leakage in Release**: `AppStubData` (`mytv-developer-catalog.json`), `DeveloperStubRepository`,
   `DeveloperSettingsView`, `SnapshotTestKit`, and `XCTest` symbols must never compile or link into a `Release` binary.
2. **Safe, Repeatable Rollback Validation**: Engineers must be able to rehearse rolling back to a prior commit or tag
   and verify pinned SPM integrity without mutating or discarding active local work.
3. **Resilient Incident Mitigation & Log Redaction**: Upstream `429`/`503` outages, corrupted `channels_cache.json` disk
   files, auth session revocations, and HTTP diagnostic logs must recover gracefully with zero leaked credentials.

---

## 2. Verification Pipeline & Guardrails

### 2.1 Automated Release Candidate Gate (`Scripts/release-candidate.sh`)
Running `bash Scripts/release-candidate.sh` executes a deterministic end-to-end Release audit:
1. **Governance & Static Checks**: `lint.sh`, `check_architecture_metrics.py --strict`, `check_design_tokens.py`,
   `verify_pins.py`, `verify-submodules.py`, `verify_flake_quarantine.py`, and `verify-snapshot-baselines.py`.
2. **Unsigned Simulator Release Build**:
   `xcodebuild -project myTV.xcodeproj -scheme myTV -configuration Release -destination "generic/platform=iOS Simulator" -onlyUsePackageVersionsFromResolvedFile -disableAutomaticPackageResolution -scmProvider system CODE_SIGNING_ALLOWED=NO build`.
3. **Binary & Bundle Inspection**:
   - [`Scripts/verify-snapshot-boundary.py`](../../Scripts/verify-snapshot-boundary.py) confirms `SnapshotTestKit` and
     `XCTest.framework` are absent from the compiled `Release` executable.
   - [`Scripts/check_release_fixtures.py`](../../Scripts/check_release_fixtures.py) confirms `DeveloperFixtures`,
     `mytv-developer-catalog.json`, and `DeveloperStubRepository` are absent from `myTV.app`.
   - `xcrun nm -a` confirms `DeveloperSettingsView` and `DeveloperStubRepository` symbols are stripped, and
     `Info.plist` expansion confirms non-empty `SUPABASE_URL` / `SUPABASE_PUBLISHABLE_KEY` with `AUTHKIT_ENABLED = false`.
4. **Provenance Manifest**: Emits `${RC_MANIFEST_PATH:-/tmp/MyTV_RC_Manifest.json}` recording `git_sha`, `bundle_id`
   (`com.anurag.myTV`), `version`, `build`, all 8 `"passed"` release gates, and explicit external distribution blockers.

### 2.2 Non-Destructive Rollback Rehearsal (`Scripts/rehearse-rollback.sh`)
[`Scripts/rehearse-rollback.sh`](../../Scripts/rehearse-rollback.sh) resolves a target ref (default `HEAD~1`), creates
a temporary detached `git worktree` under `$TMPDIR`, runs `verify_pins.py`, `check_design_tokens.py`, and
`Package.resolved` validation (17 pins), prints `git diff --stat` against `HEAD`, and cleans up the worktree on `EXIT`
without touching `main`.

### 2.3 Privacy-Safe Diagnostics & Incident Rehearsal Suite
- **Logging Policy**: [`AppDI.swift`](../../myTV/App/AppDI.swift) and
  [`ChannelDiskCache.swift`](../../myTV/Data/Cache/ChannelDiskCache.swift) use `FoundationKit.UnifiedLogger`;
  [`CommonNetworkingHTTPClient`](../../myTV/Data/Network/Client/HTTPClient.swift) enables `HTTPLogger.console` strictly
  under `#if DEBUG`, redacting `Authorization`, `Proxy-Authorization`, `Cookie`, `Set-Cookie`, `X-API-Key`, URL
  query tokens, and sensitive JSON fields as `<REDACTED>`.
- **Incident Test Coverage**
  ([`myTVTests/IncidentRehearsalTests.swift`](../../myTVTests/IncidentRehearsalTests.swift) — **4/4 passed** inside the
  46-test `Scripts/test-integration.sh` lane):
  - `testCorruptedDiskCacheFallsBackSafelyAndRecoversOnNextSave` (`0.005s`)
  - `testOfflineAndHTTP503FallbackToStaleCachePreservesFavorites` (`0.006s`)
  - `testHTTPLoggerScrubsSensitiveHeadersOn429And503Responses` (`0.061s`)
  - `testAuthRevocationClearsSessionAndIsolatesScopedFavorites` (`0.082s`)

---

## 3. Honest Credential & Hardware Boundaries
As documented in [`Docs/ReleaseCandidate.md`](../ReleaseCandidate.md) and
[`Docs/Runbooks/IncidentRunbook.md`](../Runbooks/IncidentRunbook.md), Apple Developer Distribution signing
certificates, provisioning profiles, signed `iphoneos` `.ipa` export, App Store Connect / TestFlight upload, and Sign
in with Apple backend key provisioning (`ADR_002`) are **credential/hardware-blocked** in local/CI simulator
environments and require an authorized release operator account.

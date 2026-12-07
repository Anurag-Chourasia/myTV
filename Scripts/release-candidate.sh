#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ -z "${DEVELOPER_DIR:-}" && -d "/Applications/Xcode 27.1.app/Contents/Developer" ]]; then
    export DEVELOPER_DIR="/Applications/Xcode 27.1.app/Contents/Developer"
fi

DERIVED="${RC_DERIVED_DATA:-${RUNNER_TEMP:-/tmp}/MyTVReleaseRC}"
MANIFEST="${RC_MANIFEST_PATH:-${RUNNER_TEMP:-/tmp}/MyTV_RC_Manifest.json}"
APP_PATH="$DERIVED/Build/Products/Release-iphonesimulator/myTV.app"
BINARY_PATH="$APP_PATH/myTV"

echo "=== [MyTV] Release Candidate Build & Verification (IOS-29) ==="

echo "--> 1. Governance & Static Checks"
bash Scripts/lint.sh
python3 Scripts/check_architecture_metrics.py --strict
python3 Scripts/check_design_tokens.py
python3 Scripts/verify_pins.py
python3 Scripts/verify-submodules.py
python3 Scripts/verify_flake_quarantine.py
python3 Scripts/verify-snapshot-baselines.py

echo "--> 2. Deterministic Unsigned Release Build (iOS Simulator)"
xcrun xcodebuild build \
    -project myTV.xcodeproj \
    -scheme myTV \
    -configuration Release \
    -destination "generic/platform=iOS Simulator" \
    -derivedDataPath "$DERIVED" \
    -onlyUsePackageVersionsFromResolvedFile \
    -disableAutomaticPackageResolution \
    -scmProvider system \
    CODE_SIGNING_ALLOWED=NO

test -f "$BINARY_PATH" || { echo "Missing Release binary at $BINARY_PATH" >&2; exit 1; }

echo "--> 3. Release Binary Boundary Checks"
python3 Scripts/verify-snapshot-boundary.py "$BINARY_PATH"
python3 Scripts/check_release_fixtures.py "$BINARY_PATH"

if xcrun nm -a "$BINARY_PATH" 2>/dev/null | grep -Eq "DeveloperSettingsView|DeveloperStubRepository"; then
    echo "ERROR: Debug Developer UI or stub symbols leaked into Release binary" >&2
    exit 1
fi
echo "Verified Release binary excludes DeveloperSettingsView and DeveloperStubRepository symbols."

echo "--> 4. Release Info.plist Configuration Checks"
python3 - "$APP_PATH/Info.plist" "$MANIFEST" "$(git rev-parse HEAD)" <<'PY'
import json
import plistlib
import sys
from pathlib import Path

plist_path = Path(sys.argv[1])
manifest_path = Path(sys.argv[2])
git_sha = sys.argv[3]

with plist_path.open("rb") as fh:
    info = plistlib.load(fh)

supabase_url = info.get("SUPABASE_URL", "")
supabase_key = info.get("SUPABASE_PUBLISHABLE_KEY", "")
authkit_enabled = info.get("AUTHKIT_ENABLED", None)

if not supabase_url or "$(" in str(supabase_url):
    raise SystemExit(f"Invalid Release SUPABASE_URL: {supabase_url!r}")
if not supabase_key or "$(" in str(supabase_key):
    raise SystemExit("Invalid or unexpanded Release SUPABASE_PUBLISHABLE_KEY")
if authkit_enabled is not False:
    raise SystemExit(f"Expected Release AUTHKIT_ENABLED=false, got {authkit_enabled!r}")

manifest = {
    "app": "MyTV",
    "git_sha": git_sha,
    "bundle_id": info.get("CFBundleIdentifier", ""),
    "version": info.get("CFBundleShortVersionString", ""),
    "build": info.get("CFBundleVersion", ""),
    "authkit_enabled": authkit_enabled,
    "release_gates": {
        "lint": "passed",
        "architecture_metrics": "passed",
        "design_tokens": "passed",
        "pins_and_submodules": "passed",
        "snapshot_boundary": "passed",
        "release_fixtures": "passed",
        "developer_ui_exclusion": "passed",
        "info_plist_expansion": "passed",
    },
    "blocked_external_steps": [
        "Apple Developer Distribution signing certificate & provisioning profile",
        "App Store Connect / TestFlight upload",
    ],
}
manifest_path.write_text(json.dumps(manifest, indent=2) + "\n")
print(f"Release Info.plist verified; RC manifest written to {manifest_path}")
PY

echo "=== [MyTV] Release Candidate Verification Succeeded ==="

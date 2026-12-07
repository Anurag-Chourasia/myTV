#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

TARGET_REF="${1:-HEAD~1}"
WORKTREE_DIR="$(mktemp -d "${TMPDIR:-/tmp}/mytv-rollback-rehearsal.XXXXXX")"

cleanup() {
    git worktree remove --force "$WORKTREE_DIR" >/dev/null 2>&1 || rm -rf "$WORKTREE_DIR"
}
trap cleanup EXIT

echo "=== [MyTV] Non-Destructive Local Rollback Rehearsal (IOS-30) ==="
echo "Target rollback ref: $TARGET_REF"
TARGET_SHA="$(git rev-parse --verify "$TARGET_REF^{commit}")"
echo "Resolved target SHA: $TARGET_SHA"

git worktree add --detach "$WORKTREE_DIR" "$TARGET_SHA" >/dev/null

echo "--> Verifying dependency pins & governance integrity in isolated rollback worktree..."
(
    cd "$WORKTREE_DIR"
    if [[ -f Scripts/verify_pins.py ]]; then
        python3 Scripts/verify_pins.py
    fi
    if [[ -f Scripts/check_design_tokens.py ]]; then
        python3 Scripts/check_design_tokens.py
    fi
    if [[ -f myTV.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved ]]; then
        python3 -c '
import json
from pathlib import Path
resolved = json.loads(Path("myTV.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved").read_text())
pins = resolved.get("pins", [])
print(f"Rollback Package.resolved pin count: {len(pins)}")
if not pins:
    raise SystemExit("Empty Package.resolved in rollback target")
'
    fi
)

echo "--> Non-destructive revert dry-run check against current HEAD..."
git diff --stat "$TARGET_SHA" HEAD | tail -n 5

echo "=== [MyTV] Rollback Rehearsal Succeeded (main working tree untouched) ==="

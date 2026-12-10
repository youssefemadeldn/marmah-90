#!/usr/bin/env bash
# Runs one user-goal walk (or the harness smoke test) on the iOS simulator and
# keeps the evidence: one screenshot per step and the flutter drive output.
#
# Usage:
#   scripts/simulator-walk.sh <app-dir> <target> <run-name> <simulator-udid>
#
# Example:
#   scripts/simulator-walk.sh player_app \
#     integration_test/goals/g_player_01_test.dart player-G-PLAYER-01 "$SIM_UDID"
#
# Staging only, exactly like scripts/emulator-walk.sh: the script refuses to run
# unless the build is the staging flavor pointed at the staging API.
#
# Evidence lands in <app-dir>/build/emulator-evidence/<run-name>/:
#   screenshots/*.png   one per step, written by test_driver/integration_test.dart
#   walk.log            the flutter drive output
#
# The walk starts from a fresh install: `flutter drive` installs the app on the
# simulator itself, and the simulator is erased before the job boots it.

set -euo pipefail

APP_DIR="${1:?app directory, e.g. player_app}"
TARGET="${2:?integration test file, e.g. integration_test/harness_smoke_test.dart}"
RUN_NAME="${3:?run name, e.g. player-G-PLAYER-01}"
DEVICE="${4:?simulator udid from xcrun simctl list devices}"

ENVIRONMENT="${ENVIRONMENT:-staging}"
STAGING_API_URL="${STAGING_API_URL:-https://marmah-staging-api.169.58.64.110.sslip.io/api/v1}"
PRODUCTION_API_URL="${PRODUCTION_API_URL:-https://marmah-api.169.58.64.110.sslip.io/api/v1}"

# --- staging guard: fail loudly rather than walk production -------------------
if [ "$ENVIRONMENT" != "staging" ]; then
  echo "REFUSING TO RUN: ENVIRONMENT is '$ENVIRONMENT'; the walks run on staging only." >&2
  exit 1
fi
if [ "$STAGING_API_URL" = "$PRODUCTION_API_URL" ]; then
  echo "REFUSING TO RUN: the staging API URL is the production URL ($PRODUCTION_API_URL)." >&2
  exit 1
fi
case "$STAGING_API_URL" in
  *marmah-staging-api*) ;;
  *)
    echo "REFUSING TO RUN: '$STAGING_API_URL' is not a staging API URL." >&2
    exit 1
    ;;
esac

cd "$APP_DIR"
if ! grep -q "$STAGING_API_URL" lib/core/constants/api_constants.dart; then
  echo "REFUSING TO RUN: $APP_DIR/lib/core/constants/api_constants.dart does not carry the staging API URL." >&2
  exit 1
fi

EVIDENCE_DIR="build/emulator-evidence/$RUN_NAME"
rm -rf "$EVIDENCE_DIR"
mkdir -p "$EVIDENCE_DIR/screenshots"

echo "== $RUN_NAME: walking $TARGET on simulator $DEVICE"
set +e
SCREENSHOT_DIR="$EVIDENCE_DIR/screenshots" flutter drive \
  --driver=test_driver/integration_test.dart \
  --target="$TARGET" \
  -d "$DEVICE" \
  --dart-define=ENVIRONMENT=staging \
  --dart-define=GIT_SHA="${GITHUB_SHA:-local}" \
  --dart-define=PLAYER_EMAIL="${MARMAH_STAGING_PLAYER_EMAIL:-}" \
  --dart-define=PLAYER_PASSWORD="${MARMAH_STAGING_PLAYER_PASSWORD:-}" \
  --dart-define=ADMIN_EMAIL="${MARMAH_STAGING_ADMIN_EMAIL:-}" \
  --dart-define=ADMIN_PASSWORD="${MARMAH_STAGING_ADMIN_PASSWORD:-}" 2>&1 | tee "$EVIDENCE_DIR/walk.log"
DRIVE_STATUS=${PIPESTATUS[0]}
set -e

echo "== $RUN_NAME: evidence in $APP_DIR/$EVIDENCE_DIR"
ls -1 "$EVIDENCE_DIR" || true
echo "== $RUN_NAME: screenshots: $(ls -1 "$EVIDENCE_DIR/screenshots" 2>/dev/null | wc -l), flutter drive exit $DRIVE_STATUS"
exit "$DRIVE_STATUS"

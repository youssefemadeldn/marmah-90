#!/usr/bin/env bash
# Builds the staging debug APK for one integration-test target, retrying the
# attempts that need the network instead of failing the whole job.
#
# Why this exists: the Gradle build resolves its plugins and dependencies from
# Maven Central on a cold cache, and Maven Central has answered 429 Too Many
# Requests to these runners more than once. A 429 is the network, not the app, and
# re-running a whole emulator job to get past it wastes a runner and an emulator
# boot. Three attempts with a growing wait get past a short burst; a real build
# error still fails, and it fails the same way on every attempt.
#
# Usage:
#   scripts/build-staging-apk.sh <app-dir> <target>
#
# Example:
#   scripts/build-staging-apk.sh player_app integration_test/harness_smoke_test.dart
#
# The credentials reach the build the same way they always have: as --dart-define
# values taken from the environment, never written to a file and never printed.

set -euo pipefail

APP_DIR="${1:?app directory, e.g. player_app}"
TARGET="${2:?integration test target, e.g. integration_test/harness_smoke_test.dart}"
ATTEMPTS="${BUILD_ATTEMPTS:-3}"
DELAY="${BUILD_RETRY_SECONDS:-20}"
ENVIRONMENT="${ENVIRONMENT:-staging}"
LOG="${BUILD_LOG:-/tmp/build-staging-apk.log}"

if [ "$ENVIRONMENT" != "staging" ]; then
  echo "REFUSING TO BUILD: ENVIRONMENT is '$ENVIRONMENT'; the walks build staging only." >&2
  exit 1
fi

cd "$APP_DIR"

# The locale the app starts in, when the caller asks for one. Empty means the
# define is not passed at all, so the app keeps its own default (Arabic).
LOCALE_DEFINES=()
if [ -n "${START_LOCALE:-}" ]; then
  LOCALE_DEFINES+=("--dart-define=START_LOCALE=$START_LOCALE")
fi

# Stage the large fixture only for this walk, not ordinary APK or store builds.
PICKER_ASSET=assets/walk/walk-photo.png
case "$APP_DIR:$TARGET" in
  player_app:integration_test/goals/g_media_11_test.dart)
    PICKER_ASSET=assets/walk/g-media-11-4000.jpg
    if [ -e "$PICKER_ASSET" ]; then
      echo "== build: temporary fixture path already exists" >&2
      exit 1
    fi
    trap 'rm -f -- "$PICKER_ASSET"' EXIT
    cp ../scripts/fixtures/g-media-11-4000.jpg "$PICKER_ASSET"
    ;;
esac

attempt=1
while : ; do
  echo "== build: attempt $attempt of $ATTEMPTS: $APP_DIR $TARGET"
  status=0
  flutter build apk --debug --flavor staging --target "$TARGET" \
    --dart-define=ENVIRONMENT=staging \
    --dart-define="WALK_PICKER_ASSET=$PICKER_ASSET" \
    --dart-define=WALK_RUN_NONCE="${WALK_RUN_NONCE:-local}" \
    --dart-define=GIT_SHA="${GITHUB_SHA:-local}" \
    --dart-define=PLAYER_EMAIL="${MARMAH_STAGING_PLAYER_EMAIL:-}" \
    --dart-define=PLAYER_PASSWORD="${MARMAH_STAGING_PLAYER_PASSWORD:-}" \
    --dart-define=ADMIN_EMAIL="${MARMAH_STAGING_ADMIN_EMAIL:-}" \
    --dart-define=ADMIN_PASSWORD="${MARMAH_STAGING_ADMIN_PASSWORD:-}" \
    --dart-define=SEEDED_PLAYER_EMAIL="${MARMAH_SEEDED_PLAYER_EMAIL:-}" \
    --dart-define=SEEDED_PLAYER_PASSWORD="${MARMAH_SEEDED_PLAYER_PASSWORD:-}" \
    ${LOCALE_DEFINES[@]+"${LOCALE_DEFINES[@]}"} \
    2>&1 | tee "$LOG" || status=$?

  if [ "$status" = "0" ]; then
    echo "== build: done on attempt $attempt"
    if [ -n "${APK_OUT:-}" ]; then
      # One APK per walk, kept where the emulator step can install it later.
      cp "build/app/outputs/flutter-apk/app-${ENVIRONMENT}-debug.apk" "$APK_OUT"
      echo "== build: $APK_OUT"
    fi
    exit 0
  fi

  # The SDK's own downloads belong in this list: on run 49354255097 the NDK zip arrived truncated
  # ("Error reading Zip content from a SeekableByteChannel"), sdkmanager exited 1, and the build was
  # called a compile error and not retried, so a day of walks ended on a half-downloaded package.
  if grep -qE 'Received status code 429|Too Many Requests|Gradle threw an error while downloading artifacts from the network|Could not GET .https://|while preparing SDK package|Error reading Zip content|sdkmanager.*non-zero exit value 1' "$LOG"; then
    echo "== build: attempt $attempt failed while downloading build dependencies or the Android SDK (a 429, a truncated SDK package, or an incomplete download); that is the network, not the app" >&2
  else
    echo "== build: attempt $attempt failed to compile, and a compile error reads the same on every attempt" >&2
    exit "$status"
  fi

  if [ "$attempt" -ge "$ATTEMPTS" ]; then
    echo "== build: giving up after $attempt attempts; the last attempt's output is in $LOG" >&2
    exit "$status"
  fi

  echo "== build: waiting ${DELAY}s before attempt $((attempt + 1))"
  sleep "$DELAY"
  attempt=$((attempt + 1))
  DELAY=$((DELAY * 3))
done

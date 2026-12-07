#!/usr/bin/env bash
# Writes one flavor's google-services.json where the Android build reads it,
# from stdin, so the file is never committed and never printed.
#
# Usage:
#   printf '%s' "$GS_STAGING" | scripts/write-monitoring-config.sh \
#     player_app staging com.marmah90.player.staging
#
# The Android build applies the Google services and Crashlytics plugins only
# when android/app/src/<flavor>/google-services.json exists (see the app's
# build.gradle.kts), so this script is what turns monitoring and push on for a
# build. Empty input writes nothing and says so: a checkout without the secret
# still builds, with monitoring and push off, exactly as on a dev machine.
#
# Nothing here echoes the config. It prints the Firebase project id, the package
# ids the config carries and how many clients it has, which is enough to tell a
# usable config from the wrong one without leaking a key.

set -euo pipefail

APP_DIR="${1:?app directory, e.g. player_app}"
FLAVOR="${2:?flavor, e.g. staging}"
PACKAGE_ID="${3:?android package id, e.g. com.marmah90.player.staging}"

APP_ANDROID="$APP_DIR/android/app"
TARGET="$APP_ANDROID/src/$FLAVOR/google-services.json"

# One config at a time. The plugin looks in all three places, so a file left
# behind for another flavor would be picked up by this build too.
rm -f "$APP_ANDROID/google-services.json" \
      "$APP_ANDROID/src/prod/google-services.json" \
      "$APP_ANDROID/src/staging/google-services.json"

JSON="$(cat)"
if [ -z "${JSON//[[:space:]]/}" ]; then
  echo "no monitoring config for $PACKAGE_ID: nothing on stdin (monitoring and push stay off)"
  exit 0
fi

mkdir -p "$(dirname "$TARGET")"
printf '%s' "$JSON" > "$TARGET"
chmod 600 "$TARGET"

if ! jq -e . "$TARGET" >/dev/null 2>&1; then
  rm -f "$TARGET"
  echo "REFUSING: the monitoring config for $PACKAGE_ID is not valid JSON (nothing was written)" >&2
  exit 1
fi

if ! jq -e --arg pkg "$PACKAGE_ID" \
  'any(.client[]?; .client_info.android_client_info.package_name == $pkg)' \
  "$TARGET" >/dev/null; then
  carried="$(jq -r '[.client[]?.client_info.android_client_info.package_name] | join(", ")' "$TARGET")"
  rm -f "$TARGET"
  echo "REFUSING: the monitoring config has no client for $PACKAGE_ID; it carries: ${carried:-none}" >&2
  exit 1
fi

echo "monitoring config written for $PACKAGE_ID" \
  "(project $(jq -r '.project_info.project_id // "unknown"' "$TARGET")," \
  "$(jq -r '.client | length' "$TARGET") clients)"

#!/usr/bin/env bash
# Builds one APK per walk, before any emulator is running.
#
# Why: the walks used to build their own APK while the emulator was already up.
# On a four-core runner that put a Gradle build and a software-rendered emulator
# on the same four cores, and the guest noticed: the walks around it logged
# "Skipped 105 frames" at app start (two seconds of dropped frames), and the
# launcher raised "Pixel Launcher isn't responding" between two walks, over the
# next walk's screen. An ANR dialog covers the bottom of the screen, where the
# confirm button of a booking walk sits.
#
# So the builds happen here, with the box to themselves, and the emulator step
# only installs and walks (scripts/run-walks.sh passes the APK through
# PREBUILT_APK). The build is the same build: scripts/build-staging-apk.sh, with
# its retry for a Maven Central 429.
#
# Usage:
#   scripts/build-walk-apks.sh player
#   scripts/build-walk-apks.sh admin
#
# The APKs land in build/walk-apks/<run name>.apk (APK_DIR overrides).

set -euo pipefail

ROLE="${1:?role: player, player-push or admin}"
REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
APK_DIR="${APK_DIR:-$PWD/build/walk-apks}"

mkdir -p "$APK_DIR"
APK_DIR=$(cd "$APK_DIR" && pwd)
LIST=$(mktemp)
bash "$REPO_ROOT/scripts/walk-list.sh" "$ROLE" >"$LIST"

echo "== prebuild: $ROLE walks, APKs in $APK_DIR"
while read -r app target run _package; do
  [ -n "$app" ] || continue
  echo "== prebuild: $run"
  APK_OUT="$APK_DIR/$run.apk" \
    BUILD_LOG="$APK_DIR/$run.build.log" \
    bash "$REPO_ROOT/scripts/build-staging-apk.sh" "$app" "$target"
  [ -s "$APK_DIR/$run.apk" ] || {
    echo "== prebuild: $run produced no APK at $APK_DIR/$run.apk" >&2
    exit 1
  }
done <"$LIST"
rm -f "$LIST"
echo "== prebuild: done, $(ls -1 "$APK_DIR"/*.apk | wc -l) APKs built"

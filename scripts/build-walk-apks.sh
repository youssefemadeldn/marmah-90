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
#   scripts/build-walk-apks.sh player en    # the walk apps start in English
#
# The optional second argument is the locale the walk apps start in. Empty, the
# default, leaves the app in Arabic, which is what an ordinary walk wants. The
# workflow passes it from its own dispatch input; WALK_LOCALE does the same job
# when the script is run by hand.
#
# The APKs land in build/walk-apks/<run name>.apk (APK_DIR overrides).

set -euo pipefail

ROLE="${1:?role: player, player-push or admin}"
WALK_LOCALE="${2:-${WALK_LOCALE:-}}"
REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
APK_DIR="${APK_DIR:-$PWD/build/walk-apks}"

mkdir -p "$APK_DIR"
APK_DIR=$(cd "$APK_DIR" && pwd)
LIST=$(mktemp)
bash "$REPO_ROOT/scripts/walk-list.sh" "$ROLE" >"$LIST"
EXPECTED=$(wc -l <"$LIST")
BUILT=0

echo "== prebuild: $ROLE walks, APKs in $APK_DIR"
# Code generation runs once per app before any of its walks build. The dependency-injection file and
# the localisations are generated, and an APK built from a stale one fails at runtime with
# "Object/factory with type X is not registered inside GetIt", which reads as a bug in the app rather
# than in the build. The release builds already generate first; the walks did not, and the first
# phase C walk run paid for it.
for app in $(awk '{print $1}' "$LIST" | sort -u); do
  echo "== prebuild: generating code for $app"
  ( cd "$REPO_ROOT/$app" && dart run build_runner build --delete-conflicting-outputs </dev/null )
done
# The list is read on fd 3, not stdin: flutter is another command that reads
# stdin, and a build that eats the list would leave the emulator step with fewer
# APKs than walks. Same bug as the walk loop had; fixed in both places.
while read -r app target run _package <&3; do
  [ -n "$app" ] || continue
  echo "== prebuild: $run"
  APK_OUT="$APK_DIR/$run.apk" \
    BUILD_LOG="$APK_DIR/$run.build.log" \
    START_LOCALE="$WALK_LOCALE" \
    bash "$REPO_ROOT/scripts/build-staging-apk.sh" "$app" "$target" </dev/null
  [ -s "$APK_DIR/$run.apk" ] || {
    echo "== prebuild: $run produced no APK at $APK_DIR/$run.apk" >&2
    exit 1
  }
  BUILT=$((BUILT + 1))
done 3<"$LIST"
rm -f "$LIST"

if [ "$BUILT" -ne "$EXPECTED" ]; then
  echo "== prebuild: built $BUILT of $EXPECTED $ROLE APKs; the list and the loop disagree" >&2
  exit 1
fi
echo "== prebuild: done, $BUILT of $EXPECTED APKs built"

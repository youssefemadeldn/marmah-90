#!/usr/bin/env bash
# Runs one user-goal walk (or the harness smoke test) on the Android emulator CI
# has already booted, and keeps the evidence: one screenshot per step, a screen
# recording of the run, and the device log.
#
# Usage:
#   scripts/emulator-walk.sh <app-dir> <target> <run-name> <package-id>
#
# Example:
#   scripts/emulator-walk.sh player_app integration_test/goals/g_player_01_test.dart \
#     player-G-PLAYER-01 com.marmah90.player.staging
#
# Staging only. The script refuses to run unless the build is the staging flavor
# pointed at the staging API; nothing here can point at production.
#
# Evidence lands in <app-dir>/build/emulator-evidence/<run-name>/:
#   screenshots/*.png   one per step, written by test_driver/integration_test.dart
#   run.mp4             screen recording of the whole walk
#   logcat.txt          device log for the run (errors and failed calls)
#   walk.log            the flutter drive output
#
# The walk starts from a fresh install: the app is uninstalled first, so a goal
# that begins with "app freshly installed, no session stored" really does.
#
# Two optional checks, both for the push goals:
#   GRANT_NOTIFICATIONS=1        installs the APK, then grants POST_NOTIFICATIONS
#                                with adb. The system permission dialog is a
#                                native window a widget walk cannot answer, so the
#                                harness makes the grant and the goal's evidence
#                                says so.
#   CHECK_NOTIFICATION_TEXT=...  fails unless the device's own notification list
#                                holds that text. A system notification is not in
#                                the widget tree, and it is cancelled when the app
#                                is force-stopped at the end of the walk, so the
#                                list is read while the walk is still running.
#
# DRIVE_TIMEOUT_SECONDS (default 240) bounds one walk. A driver that never
# returns is a failed walk, not something to wait out: without this bound a
# walk that fails inside the app can sit until the job's own timeout, which
# costs the whole run and leaves no evidence behind. The longest walk here runs
# in under a minute and a half even with the slow first board paint, so 240s is
# four times the room it needs and a hang costs four minutes, not eight.

set -euo pipefail

APP_DIR="${1:?app directory, e.g. player_app}"
TARGET="${2:?integration test file, e.g. integration_test/harness_smoke_test.dart}"
RUN_NAME="${3:?run name, e.g. player-G-PLAYER-01}"
PACKAGE_ID="${4:?android package id, e.g. com.marmah90.player.staging}"

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
ENVIRONMENT="${ENVIRONMENT:-staging}"
STAGING_API_URL="${STAGING_API_URL:-https://marmah-staging-api.169.58.64.110.sslip.io/api/v1}"
PRODUCTION_API_URL="${PRODUCTION_API_URL:-https://marmah-api.169.58.64.110.sslip.io/api/v1}"
DEVICE="${DEVICE:-emulator-5554}"
DRIVE_TIMEOUT_SECONDS="${DRIVE_TIMEOUT_SECONDS:-240}"
APK_PATH="build/app/outputs/flutter-apk/app-${ENVIRONMENT}-debug.apk"

# A walk can be handed the APK it should install instead of building one. The
# emulator step does that now: scripts/build-walk-apks.sh builds every walk's APK
# before the emulator boots, because a Gradle build and a software-rendered
# emulator on the same four cores starved the guest badly enough for the launcher
# to raise "Pixel Launcher isn't responding" between two walks.
PREBUILT_APK="${PREBUILT_APK:-}"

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

if [ -n "$PREBUILT_APK" ]; then
  [ -s "$PREBUILT_APK" ] || {
    echo "== $RUN_NAME: the APK it was handed is not there: $PREBUILT_APK" >&2
    exit 1
  }
  APK_PATH="$PREBUILT_APK"
  echo "== $RUN_NAME: using the APK built before the emulator booted ($APK_PATH)"
else
  # The build lives in its own script so that a Maven Central 429 is retried with
  # a wait instead of costing the whole job; see scripts/build-staging-apk.sh.
  echo "== $RUN_NAME: building the staging test build for $TARGET"
  BUILD_LOG="$EVIDENCE_DIR/build.log" \
    bash "$REPO_ROOT/scripts/build-staging-apk.sh" "$REPO_ROOT/$APP_DIR" "$TARGET"
fi

echo "== $RUN_NAME: fresh install, so the walk starts with no stored session"
adb -s "$DEVICE" uninstall "$PACKAGE_ID" >/dev/null 2>&1 || true
adb -s "$DEVICE" logcat -c || true

if [ "${GRANT_NOTIFICATIONS:-0}" = "1" ]; then
  # The grant needs the app installed, and flutter drive would install it after
  # this point, so install the same APK here first and let the drive reuse it.
  echo "== $RUN_NAME: the harness grants POST_NOTIFICATIONS; the system dialog cannot be tapped by a widget walk"
  adb -s "$DEVICE" install -r "$APK_PATH" >/dev/null
  adb -s "$DEVICE" shell pm grant "$PACKAGE_ID" android.permission.POST_NOTIFICATIONS \
    || echo "could not grant POST_NOTIFICATIONS" >&2
  adb -s "$DEVICE" shell dumpsys package "$PACKAGE_ID" | grep -m1 POST_NOTIFICATIONS || true
fi

echo "== $RUN_NAME: recording the screen"
adb -s "$DEVICE" shell rm -f /sdcard/run.mp4 || true
adb -s "$DEVICE" shell screenrecord --bit-rate 4000000 --time-limit 180 /sdcard/run.mp4 &
RECORDER_PID=$!
sleep 3

# A notification posted by the app is cancelled when the app is force-stopped,
# and flutter drive force-stops it the moment the walk ends. So the device's
# notification list is read while the walk is still running, not after it: the
# post-run dump would be empty for a notification that did arrive.
POLL_STOP="$EVIDENCE_DIR/.stop-polling"
POLL_PID=""
if [ -n "${CHECK_NOTIFICATION_TEXT:-}" ]; then
  rm -f "$POLL_STOP" "$EVIDENCE_DIR/notifications-hit.txt"
  (
    while [ ! -f "$POLL_STOP" ]; do
      adb -s "$DEVICE" shell dumpsys notification --noredact >"$EVIDENCE_DIR/notifications-live.txt" 2>/dev/null || true
      if grep -qF "$CHECK_NOTIFICATION_TEXT" "$EVIDENCE_DIR/notifications-live.txt" 2>/dev/null; then
        cp "$EVIDENCE_DIR/notifications-live.txt" "$EVIDENCE_DIR/notifications-hit.txt"
      fi
      sleep 2
    done
  ) &
  POLL_PID=$!
fi

# The emulator has to be answering before a walk starts. A device that has gone
# offline makes flutter drive fail to attach, and that is a device failure, not a
# failed walk: the two have to read differently in the report.
echo "== $RUN_NAME: checking the device is answering"
if ! timeout 60 adb -s "$DEVICE" wait-for-device; then
  echo "== $RUN_NAME: the device never came back; this is a device failure, not a failed walk" >&2
  exit 2
fi
if [ "$(adb -s "$DEVICE" get-state 2>/dev/null)" != "device" ]; then
  echo "== $RUN_NAME: the device is not in the device state; this is a device failure, not a failed walk" >&2
  exit 2
fi

# The api-34 image's launcher sometimes answers "Pixel Launcher isn't responding"
# with a system dialog on top of the app. A widget walk cannot dismiss a system
# dialog, so the tap it was making lands nowhere and the walk sits until its
# timeout - twice now, on different goals, with the dialog visible in the run's own
# recording. The dialogs are turned off for the device; a real crash still shows in
# logcat and in the recording, and the walk still fails on the screen it cannot
# reach.
echo "== $RUN_NAME: turning off system error dialogs, which a widget walk cannot dismiss"
adb -s "$DEVICE" shell settings put global hide_error_dialogs 1 >/dev/null 2>&1 ||
  echo "== $RUN_NAME: could not turn off system error dialogs" >&2

# That setting stops a new "isn't responding" dialog from being raised. It does
# not clear one that is already up, and one was up for a whole walk: run
# 48047227505 has "Pixel Launcher isn't responding" over G-PLAYER-07 from its
# first frame to its last, raised while the walk's own build had the machine
# loaded, and it covers the bottom of the screen where the confirm button sits.
# A walk that has to tap there can lose its tap to the dialog. So anything on
# screen from before this walk is closed before the app starts.
adb -s "$DEVICE" shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null 2>&1 || true
if adb -s "$DEVICE" shell dumpsys window 2>/dev/null | grep -qi "not responding"; then
  echo "== $RUN_NAME: a system dialog was already up; dismissing it"
  adb -s "$DEVICE" shell input keyevent KEYCODE_BACK >/dev/null 2>&1 || true
  sleep 1
  if adb -s "$DEVICE" shell dumpsys window 2>/dev/null | grep -qi "not responding"; then
    echo "== $RUN_NAME: the dialog is still up, so this walk may lose a tap to it" >&2
  fi
fi

echo "== $RUN_NAME: walking $TARGET (stopped after ${DRIVE_TIMEOUT_SECONDS}s if the driver does not return)"
set +e
timeout --signal=INT --kill-after=30 "$DRIVE_TIMEOUT_SECONDS" \
  env SCREENSHOT_DIR="$EVIDENCE_DIR/screenshots" flutter drive \
  --driver=test_driver/integration_test.dart \
  --target="$TARGET" \
  --use-application-binary="$APK_PATH" \
  --flavor staging \
  --dart-define=ENVIRONMENT=staging \
  -d "$DEVICE" 2>&1 | tee "$EVIDENCE_DIR/walk.log"
DRIVE_STATUS=${PIPESTATUS[0]}
set -e

if [ -n "$POLL_PID" ]; then
  touch "$POLL_STOP"
  wait "$POLL_PID" >/dev/null 2>&1 || true
fi

# A walk that never attached did not fail; the device did. Say which, because the
# two call for different work: a lost emulator is a runner problem, a failed step
# is the app's.
if grep -qE 'adb: device offline|Service has disappeared|Connection refused.*errno = 111' "$EVIDENCE_DIR/walk.log" 2>/dev/null; then
  echo "== $RUN_NAME: the emulator went offline or stopped answering during the walk, so the driver never attached or lost the app; this is a device failure, not a failed walk" >&2
  DRIVE_STATUS=2
fi

if [ "$DRIVE_STATUS" = "124" ] || [ "$DRIVE_STATUS" = "137" ]; then
  echo "== $RUN_NAME: the driver never returned; stopped after ${DRIVE_TIMEOUT_SECONDS}s and counted as a failed walk" | tee -a "$EVIDENCE_DIR/walk.log"
  DRIVE_STATUS=1
fi

# A failure raised inside a step prints the step and its reason. An error raised
# outside a step, such as an app-side future completing with an error or a helper
# that throws between steps, goes to the test framework's own handler instead, and
# all the log keeps is the framework complaining that it could not report it. That
# happened on admin-G-ADMIN-07 (run 48059954043) and left a red walk with no
# reason in the log. Print the walk's own last words so the reason always lands
# where the run is read.
if [ "$DRIVE_STATUS" != "0" ]; then
  # The app's own screenshot path is the first thing to go quiet when a walk goes
  # wrong: G-PLAYER-07 failed on run 48065302616 and took no screenshot at all,
  # not even for the steps that passed, so the only picture of that run came from
  # the video. The device can always be asked directly, and the app is still on
  # screen here because the driver is what stopped.
  adb -s "$DEVICE" exec-out screencap -p >"$EVIDENCE_DIR/failed.png" 2>/dev/null \
    || echo "== $RUN_NAME: no screencap of the failed screen" >&2
fi

if [ "$DRIVE_STATUS" != "0" ] && [ -f "$EVIDENCE_DIR/walk.log" ]; then
  if ! grep -q "FAILED:" "$EVIDENCE_DIR/walk.log"; then
    echo "== $RUN_NAME: the walk failed without naming a step; its last lines follow" >&2
    grep -v '\[http\]' "$EVIDENCE_DIR/walk.log" | tail -15 >&2 || true
  fi
fi

sleep 1
adb -s "$DEVICE" shell pkill -INT screenrecord >/dev/null 2>&1 || true
kill -INT "$RECORDER_PID" >/dev/null 2>&1 || true
wait "$RECORDER_PID" >/dev/null 2>&1 || true
sleep 2
adb -s "$DEVICE" pull /sdcard/run.mp4 "$EVIDENCE_DIR/run.mp4" || echo "no recording pulled" >&2
adb -s "$DEVICE" logcat -d >"$EVIDENCE_DIR/logcat.txt" || true

if [ -n "${CHECK_NOTIFICATION_TEXT:-}" ]; then
  echo "== $RUN_NAME: reading the device notification list"
  adb -s "$DEVICE" shell dumpsys notification --noredact > "$EVIDENCE_DIR/notifications.txt" || true
  hit=""
  for f in "$EVIDENCE_DIR/notifications-hit.txt" "$EVIDENCE_DIR/notifications.txt"; do
    if [ -f "$f" ] && grep -qF "$CHECK_NOTIFICATION_TEXT" "$f"; then hit="$f"; break; fi
  done
  if [ -n "$hit" ]; then
    echo "== $RUN_NAME: the device notification list carries '$CHECK_NOTIFICATION_TEXT' (seen in $(basename "$hit"))"
    grep -n -B2 -A2 -F "$CHECK_NOTIFICATION_TEXT" "$hit" | head -20 || true
  else
    echo "== $RUN_NAME: NO notification carrying '$CHECK_NOTIFICATION_TEXT' on the device, in any reading taken during the walk" >&2
    DRIVE_STATUS=1
  fi
fi

SHOTS=$(ls -1 "$EVIDENCE_DIR/screenshots" 2>/dev/null | wc -l)
# Every step of every walk keeps a picture, so a walk that reports success and
# left none did not do what its log says: the screenshots are the evidence, and a
# green with no evidence is the same kind of green as a loop that walked one walk.
if [ "$DRIVE_STATUS" = "0" ] && [ "$SHOTS" -eq 0 ]; then
  echo "== $RUN_NAME: the walk reported success but left no screenshot, so there is nothing showing it ran" >&2
  DRIVE_STATUS=1
fi

# A test-level error in the log is red whatever flutter drive exited with.
# G-PLAYER-14 on run 48081713048 logged the framework's own complaint and
# exited 0, so the harness counted a walk green that had an error inside it.
#
# Not on a lost emulator, though: a walk whose device went away is a device
# failure (status 2), and run-walks.sh stops the run on that instead of walking
# the rest against a dead device. Reading the driver's own complaint as a step
# failure would turn one lost emulator into a run full of red walks.
if [ "$DRIVE_STATUS" != "2" ] && [ -f "$EVIDENCE_DIR/walk.log" ]; then
  TEST_ERROR=$(grep -nE '\[E\][[:space:]]*$|_pendingExceptionDetails != null|A test overrode FlutterError\.onError' "$EVIDENCE_DIR/walk.log" | head -3 || true)
  if [ -n "$TEST_ERROR" ]; then
    echo "== $RUN_NAME: the walk log carries a test-level error, so this walk is red even though flutter drive exited $DRIVE_STATUS:" >&2
    printf '%s\n' "$TEST_ERROR" >&2
    DRIVE_STATUS=1
  fi

  # The app's entrypoint ran more than once inside one walk. The second run
  # starts on top of an app that is already up and can freeze on a screen that
  # never hands over (run 48081713048, G-PLAYER-01 sat on the brand splash for
  # eight minutes). A runner start-up problem, said as such.
  BOOTS=$(grep -c 'Start locale loaded' "$EVIDENCE_DIR/walk.log" 2>/dev/null || true)
  if [ "${BOOTS:-0}" -gt 1 ]; then
    echo "== $RUN_NAME: the app started ${BOOTS} times inside one walk; that is a runner start-up problem, not a step failure" >&2
    DRIVE_STATUS=1
  fi
fi

# Two steps whose pictures are byte-identical did not move the screen: the
# second step's assertions read the tree the first one left, so its green proves
# nothing about what the goal names (G-PLAYER-14 on run 48081713048 kept the
# same picture for two steps).
#
# One exception, decided by the walk and not by anyone's word: a step whose body
# left the widget tree exactly as it found it keeps -still in its file name, and
# only such a picture may repeat the one before it. That is a step that only read
# the screen the previous step opened, or one that navigated away and came back to
# the same state; the sameness is the proof. A step that changed anything in the
# tree cannot carry the marker, so a state change can never be waved through.
if [ "$DRIVE_STATUS" = "0" ] && [ "$SHOTS" -gt 1 ]; then
  prev_sum=""
  prev_shot=""
  for shot in $(ls -1 "$EVIDENCE_DIR/screenshots" | sort); do
    sum=$(md5sum "$EVIDENCE_DIR/screenshots/$shot" | cut -d' ' -f1)
    if [ -n "$prev_sum" ] && [ "$sum" = "$prev_sum" ]; then
      case "$shot" in
        *-still.png)
          echo "== $RUN_NAME: $shot is the same picture as $prev_shot, and it is a step that left the screen alone (named -still), so it is allowed"
          ;;
        *)
          echo "== $RUN_NAME: two steps kept the same picture ($prev_shot and $shot) and the later one moved the screen, so its shot is the frame from before the step ran and this walk is red" >&2
          DRIVE_STATUS=1
          ;;
      esac
    fi
    prev_sum="$sum"
    prev_shot="$shot"
  done
fi

echo "== $RUN_NAME: evidence in $APP_DIR/$EVIDENCE_DIR"
ls -1 "$EVIDENCE_DIR" || true
echo "== $RUN_NAME: screenshots: $SHOTS, flutter drive exit $DRIVE_STATUS"
exit "$DRIVE_STATUS"

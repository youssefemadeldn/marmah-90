#!/usr/bin/env bash
# Walks one role's goals on the emulator that is already up, installing an APK
# that was built before the emulator booted.
#
# One list (scripts/walk-list.sh) feeds both this and scripts/build-walk-apks.sh,
# so the build step and the walk step cannot drift apart. A failed walk stops the
# ones after it, which is why the sign-out walk is last.
#
# While it runs it samples the box: the host's load average and CPU line, its
# memory, and the guest's own CPU, every few seconds, into
# build/walk-apks/runner-<role>.log. That log is what says whether the runner was
# saturated while a walk was on screen, instead of leaving it to be guessed from
# an ANR dialog in a recording.
#
# Usage:
#   scripts/run-walks.sh player
#   scripts/run-walks.sh admin
#
# The emulator step calls this, and it passes each walk its APK through
# PREBUILT_APK, so scripts/emulator-walk.sh builds nothing.

set -euo pipefail

ROLE="${1:?role: player, player-push or admin}"
REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
APK_DIR="${APK_DIR:-$PWD/build/walk-apks}"
SAMPLE_LOG="${SAMPLE_LOG:-$APK_DIR/runner-$ROLE.log}"
DEVICE="${DEVICE:-emulator-5554}"

mkdir -p "$APK_DIR"

sample() {
  local stamp
  while : ; do
    stamp=$(date -u +%H:%M:%S)
    {
      printf '%s host %s\n' "$stamp" "$(uptime | sed 's/^ *//')"
      printf '%s cpu  %s\n' "$stamp" "$(top -bn1 | grep -m1 '%Cpu' | sed 's/^ *//')"
      printf '%s mem  %s\n' "$stamp" "$(free -m | awk '/^Mem:/{printf "used %sMB of %sMB, available %sMB", $3, $2, $7}')"
    } >>"$SAMPLE_LOG" 2>&1
    sleep 5
  done
}

sampler_pid=''
cleanup() {
  if [ -n "$sampler_pid" ]; then kill "$sampler_pid" 2>/dev/null || true; fi
}
trap cleanup EXIT

: >"$SAMPLE_LOG"
sample &
sampler_pid=$!

LIST=$(mktemp)
bash "$REPO_ROOT/scripts/walk-list.sh" "$ROLE" >"$LIST"
EXPECTED=$(wc -l <"$LIST")
RAN=0
FAILED=''

# The list is read on fd 3, not on stdin: a walk is a script full of commands, and
# one of them reading stdin eats the rest of the list. That is not hypothetical -
# the first version of this loop read the list on stdin and the run walked the
# smoke test and then reported that every walk had passed (run 48056765695).
while read -r app target run package_id <&3; do
  [ -n "$app" ] || continue
  apk="$APK_DIR/$run.apk"
  if [ ! -s "$apk" ]; then
    echo "== walks: $run has no prebuilt APK at $apk, so it cannot run" >&2
    exit 1
  fi
  echo "== walks: $run"
  # G-ADMIN-10 books from an Available slot on the next business date, and it runs near the end
  # of the list, so its board is topped up here, immediately before it, rather than once at the
  # top of the job: the walks before it book and hold slots from the same venue, and a count
  # taken at the top is already wrong by the time this one looks (run 49897091154: six slots on
  # its board, none of them offering "book"). The seed is idempotent and adds nothing when the
  # board already has what it needs.
  case "$run" in
    admin-G-MEDIA-02)
      echo "== walks: emptying the club gallery G-MEDIA-02 counts"
      bash "$REPO_ROOT/scripts/reset-club-gallery.sh" \
        || echo "== walks: the gallery could not be emptied; G-MEDIA-02 will say what it counted" >&2
      ;;
    admin-G-ADMIN-10)
      echo "== walks: topping up the board G-ADMIN-10 reads"
      SLOTS_TO_ADD="${G_ADMIN_10_SLOTS:-3}" \
        bash "$REPO_ROOT/scripts/seed-admin-board.sh" --days-ahead 1 \
        || echo "== walks: the seed could not top up G-ADMIN-10's board; the walk will say what it found" >&2
      ;;
  esac
  # The guest's own CPU, next to the host's: if the host is fine and the guest is
  # not, the problem is inside the emulator, not on the box.
  adb -s "$DEVICE" shell dumpsys cpuinfo 2>/dev/null | head -4 \
    | sed "s/^/== walks: guest cpu before $run: /" >>"$SAMPLE_LOG" || true
  status=0
  PREBUILT_APK="$apk" \
    bash "$REPO_ROOT/scripts/emulator-walk.sh" "$app" "$target" "$run" "$package_id" </dev/null || status=$?
  RAN=$((RAN + 1))
  if [ "$status" = "2" ]; then
    # The emulator itself went away. Every walk after this one would fail the same
    # way, so the rest of the list waits for the next run.
    echo "== walks: $run lost the emulator, so the rest of the list did not run" >&2
    rm -f "$LIST"
    exit 1
  fi
  if [ "$status" != "0" ]; then
    FAILED="$FAILED $run"
  fi
done 3<"$LIST"
rm -f "$LIST"

# Said out loud, because a loop that walks fewer than the list is a green run that
# tested almost nothing.
if [ "$RAN" -ne "$EXPECTED" ]; then
  echo "== walks: $RAN of $EXPECTED $ROLE walks ran; the list and the loop disagree" >&2
  exit 1
fi

# One failed walk does not stop the list any more. It used to, and a single red
# walk on the ninth of sixteen hid the seven after it: the run said nothing about
# them and the next fix was guessed rather than read. Every walk now runs and the
# job fails at the end, naming all of them.
if [ -n "$FAILED" ]; then
  echo "== walks: walked $RAN of $EXPECTED $ROLE walks; failed:$FAILED" >&2
  exit 1
fi

echo "== walks: every $ROLE walk passed ($RAN of $EXPECTED)"

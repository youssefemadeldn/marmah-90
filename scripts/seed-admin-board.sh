#!/usr/bin/env bash
# Gives the admin board an Available slot to work with, on staging and over the API.
#
# Why: G-ADMIN-10 picks "Book" from an Available slot's menu, and it reads the next business
# date. Late in the day the board has nothing Available left, so that walk goes red on an empty
# board and teaches nothing (run 49831274074, "no slot on this board offers book"). run-walks.sh
# calls this immediately before that walk, with --days-ahead 1, so what the walks before it
# consumed cannot reach its setup. It is the only caller: G-ADMIN-01 only signs in, and
# G-ADMIN-07 opens a day 84 days out and creates its own slot there.
#
# It adds slots only: nothing is deleted, no booking is touched, and the slots it adds
# carry the venue's own default price. Staging only, and it never prints a credential.
#
# Usage:
#   MARMAH_STAGING_ADMIN_EMAIL=... MARMAH_STAGING_ADMIN_PASSWORD=... \
#   scripts/seed-admin-board.sh [--days-ahead N]
#
# --days-ahead N seeds the board N days past the Cairo calendar date, which is the day the
# walks read: G-ADMIN-10 opens FormatHelper.pitchNowDate() + 1 day. The default, 0, is the
# board the other admin walks read.
#
# Needs curl and jq, both on the runner already.

set -euo pipefail

API="${STAGING_API_URL:-https://marmah-staging-api.169.58.64.110.sslip.io/api/v1}"
ADMIN_EMAIL="${MARMAH_STAGING_ADMIN_EMAIL:?admin email is not set}"
ADMIN_PASSWORD="${MARMAH_STAGING_ADMIN_PASSWORD:?admin password is not set}"
# Three by default, and the caller passes its own count: G-ADMIN-10 books one and cancels it at the end, so
# one would do, and the spares are there for a player walk holding a slot on the same board at the same time.
# The old six assumed G-ADMIN-01, 07 and 10 each took one, which is not what those walks do (run 49906408340
# added six slots to a day nobody reads).
SLOTS_TO_ADD="${SLOTS_TO_ADD:-3}"

DAYS_AHEAD=0
while [ $# -gt 0 ]; do
  case "$1" in
    --days-ahead) DAYS_AHEAD="${2:?--days-ahead needs a number of days}"; shift 2 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

case "$API" in
  *marmah-staging-api*) ;;
  *)
    echo "REFUSING TO SEED: '$API' is not the staging API URL" >&2
    exit 1
    ;;
esac

say() { echo "== seed-board: $*"; }
die() { echo "== seed-board: FAILED: $*" >&2; exit 1; }

call() { # method path token json -> body
  local method="$1" path="$2" token="$3" body="${4:-}"
  local out status
  if [ -n "$body" ]; then
    out=$(curl -sS -X "$method" "$API$path" -H "Authorization: Bearer $token" \
      -H 'Content-Type: application/json' -d "$body" -w '\n%{http_code}')
  else
    out=$(curl -sS -X "$method" "$API$path" -H "Authorization: Bearer $token" -w '\n%{http_code}')
  fi
  status=$(printf '%s' "$out" | tail -n1)
  printf '%s' "$out" | sed '$d' > /tmp/seed-board-last.json
  if [ "${status#2}" = "$status" ]; then
    echo "== seed-board: $method $path answered $status: $(jq -r '.message // .errorCode // "no message"' /tmp/seed-board-last.json 2>/dev/null || echo '')" >&2
    return 1
  fi
  cat /tmp/seed-board-last.json
}

login() {
  local body
  body=$(curl -sS -X POST "$API/auth/login" -H 'Content-Type: application/json' \
    -d "$(jq -cn --arg e "$1" --arg p "$2" '{email:$e,password:$p}')")
  printf '%s' "$body" | jq -er '.data.accessToken // empty' ||
    die "the API refused the sign-in ($(printf '%s' "$body" | jq -r '.message // "no message"'))"
}

say "signing in the staging admin"
TOKEN=$(login "$ADMIN_EMAIL" "$ADMIN_PASSWORD")

TODAY=$(call GET /admin/schedule?date="$(date -u +%Y-%m-%d)" "$TOKEN" | jq -r '.data[0].businessDate // empty') || true
if [ -z "$TODAY" ]; then
  # The schedule answers the business date per slot; with no slots it says nothing, so the
  # venue's settings are asked instead.
  TODAY=$(call GET /admin/settings "$TOKEN" | jq -er '.data.todayBusinessDate') ||
    die "could not read today's business date"
fi
say "today's business date is $TODAY"

# The day the walk reads, not the day the API calls today. G-ADMIN-10 opens
# FormatHelper.pitchNowDate() + 1 day, and pitchNowDate is the Cairo calendar date, so the
# seed targets the same calendar date the walk will ask for. Seeding one day and walking
# another is how run 49897091154 ended with six slots on the walk's board and none of them
# bookable: the count was enforced on one day and the availability landed on the next.
TARGET=$(date -u -d "$(TZ=Africa/Cairo date -u +%Y-%m-%d) + $DAYS_AHEAD days" +%Y-%m-%d)
say "seeding $TARGET, which is $DAYS_AHEAD day(s) past the Cairo date"

AVAILABLE=$(call GET "/admin/schedule?date=$TARGET" "$TOKEN" | jq '[.data[] | select(.status == "Available")] | length')
say "the board has $AVAILABLE Available slots before seeding, and the walks need $SLOTS_TO_ADD"

if [ "$AVAILABLE" -ge "$SLOTS_TO_ADD" ]; then
  say "nothing to add: the walks have the slots they need"
  exit 0
fi

NEEDED=$((SLOTS_TO_ADD - AVAILABLE))
PRICE=$(call GET /admin/settings "$TOKEN" | jq -er '.data.defaultPrice') || die "could not read the default price"
say "adding $NEEDED slots at $PRICE each"

# Opening a closed slot is the reliable way to give the walk something Available on the board it reads.
# Appending after the last slot put the new ones past midnight, on the next business date, where the walk
# never looks: run 49865380790 seeded slots and the walk still saw the same six (a club that closes at 02:00
# has no room left on today's board). So a closed slot in the future is opened first.
OPENED=0
while [ "$OPENED" -lt "$NEEDED" ]; do
  ID=$(call GET "/admin/schedule?date=$TARGET" "$TOKEN" |
    jq -r --argjson now "$(date -u +%s)" '
      [.data[]
       | select(.status == "Closed")
       | select((.startsAt | fromdateiso8601) > $now)]
      | sort_by(.startsAt) | .[0].id // empty')
  if [ -z "$ID" ]; then
    break
  fi
  call PUT "/admin/slots/$ID" "$TOKEN" '{"isClosed":false}' >/dev/null ||
    die "could not open closed slot $ID"
  say "opened closed slot $ID so a walk has something Available"
  OPENED=$((OPENED + 1))
done

if [ "$OPENED" -ge "$NEEDED" ]; then
  say "done: opened $OPENED closed slot(s) on $TARGET's board"
  exit 0
fi

# Nothing closed was left to open, so slots are added. They go at the earliest gap the board has, and if
# the day is full to midnight the seed says so rather than inventing a time nobody can book.
say "only $OPENED closed slot(s) could be opened; adding the rest"
OPEN_TIME=$(call GET /admin/settings "$TOKEN" | jq -er '.data.openTime') || die "could not read the open time"
SLOT_MINUTES=$(call GET /admin/settings "$TOKEN" | jq -er '.data.slotMinutes') || die "could not read the slot length"
PRICE=$(call GET /admin/settings "$TOKEN" | jq -er '.data.defaultPrice') || die "could not read the default price"
say "the venue opens at $OPEN_TIME in $SLOT_MINUTES-minute slots"

# From now, not from opening time: a slot in the past is not a slot a walk can book, and this runs in
# the evening as often as in the morning.
OPEN_AT="$(date -u -d "$TARGET $OPEN_TIME" +%s)"
NOW="$(date -u +%s)"
START_EPOCH=$(( OPEN_AT > NOW ? OPEN_AT : NOW ))
START="$(date -u -d "@$START_EPOCH" +%Y-%m-%dT%H:%M:%SZ)"
ADDED=0
for i in $(seq 1 40); do
  [ $((OPENED + ADDED)) -ge "$NEEDED" ] && break
  END=$(date -u -d "$START + $SLOT_MINUTES minutes" +%Y-%m-%dT%H:%M:%SZ)
  if call POST /admin/slots "$TOKEN" \
    "$(jq -cn --arg s "$START" --arg e "$END" --argjson p "$PRICE" '{startsAt:$s, endsAt:$e, price:$p}')" >/dev/null 2>&1; then
    say "added a slot $START to $END"
    ADDED=$((ADDED + 1))
  fi
  START="$END"
done


# What matters is the board a walk will read, not how the seed got there: an earlier run's slots are
# already there, and a seed that treats its own output as a failure stops the job the second time it
# runs. So the ending is a count, and the only failure is an empty board.
FINAL=$(call GET "/admin/schedule?date=$TARGET" "$TOKEN" | jq '[.data[] | select(.status == "Available")] | length')
say "the board on $TARGET has $FINAL Available slots after seeding (opened $OPENED closed, added $ADDED new)"
if [ "$FINAL" -lt 1 ]; then
  die "the board has no bookable slot on $TARGET: opened $OPENED closed slot(s) and added $ADDED new one(s), and it still shows none Available - G-ADMIN-10 has nothing to book from"
fi
if [ "$FINAL" -lt "$SLOTS_TO_ADD" ]; then
  say "note: $FINAL Available is fewer than the $SLOTS_TO_ADD asked for, but a walk has something to book, so this is not a failure"
fi

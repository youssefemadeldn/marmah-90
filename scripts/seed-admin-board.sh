#!/usr/bin/env bash
# Gives the admin board an Available slot to work with, on staging and over the API.
#
# Why: G-ADMIN-10 picks "Book" from an Available slot's menu, and the admin walks before
# it create bookings as they go. Late in the day the board has nothing Available left,
# so that walk goes red on an empty board and teaches nothing (run 49831274074,
# "no slot on this board offers book"). The seed adds the slots the walks need instead
# of asking a walk to make its own.
#
# It adds slots only: nothing is deleted, no booking is touched, and the slots it adds
# carry the venue's own default price. Staging only, and it never prints a credential.
#
# Usage:
#   MARMAH_STAGING_ADMIN_EMAIL=... MARMAH_STAGING_ADMIN_PASSWORD=... \
#   scripts/seed-admin-board.sh
#
# Needs curl and jq, both on the runner already.

set -euo pipefail

API="${STAGING_API_URL:-https://marmah-staging-api.169.58.64.110.sslip.io/api/v1}"
ADMIN_EMAIL="${MARMAH_STAGING_ADMIN_EMAIL:?admin email is not set}"
ADMIN_PASSWORD="${MARMAH_STAGING_ADMIN_PASSWORD:?admin password is not set}"
# Six, not three: the admin walks in the same job book slots as they go - G-ADMIN-01, 07 and 10 each
# take one - so a board with three spare at the start has none left by the time the last walk looks
# (run 49856440149: four Available at seed time, none offering "book" when G-ADMIN-10 walked).
SLOTS_TO_ADD="${SLOTS_TO_ADD:-6}"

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

AVAILABLE=$(call GET "/admin/schedule?date=$TODAY" "$TOKEN" | jq '[.data[] | select(.status == "Available")] | length')
say "the board has $AVAILABLE Available slots before seeding, and the walks need $SLOTS_TO_ADD"

if [ "$AVAILABLE" -ge "$SLOTS_TO_ADD" ]; then
  say "nothing to add: the walks have the slots they need"
  exit 0
fi

NEEDED=$((SLOTS_TO_ADD - AVAILABLE))
PRICE=$(call GET /admin/settings "$TOKEN" | jq -er '.data.defaultPrice') || die "could not read the default price"
say "adding $NEEDED slots at $PRICE each"

# Slots go at the end of the working day, where an ordinary day's board has room, and
# they are ordinary slots: the same price, the same length, nothing marked.
OPEN_TIME=$(call GET /admin/settings "$TOKEN" | jq -er '.data.openTime') || die "could not read the open time"
SLOT_MINUTES=$(call GET /admin/settings "$TOKEN" | jq -er '.data.slotMinutes') || die "could not read the slot length"
say "the venue opens at $OPEN_TIME in $SLOT_MINUTES-minute slots; new slots go after the last one on the board"

LAST_END=$(call GET "/admin/schedule?date=$TODAY" "$TOKEN" |
  jq -r '[.data[].endsAt] | sort | last // empty')
if [ -z "$LAST_END" ]; then
  die "the board has no slots at all today, so there is no end to start from"
fi
say "the last slot on the board ends at $LAST_END"

START="$LAST_END"
for i in $(seq 1 "$NEEDED"); do
  END=$(date -u -d "$START + $SLOT_MINUTES minutes" +%Y-%m-%dT%H:%M:%SZ)
  call POST /admin/slots "$TOKEN" \
    "$(jq -cn --arg s "$START" --arg e "$END" --argjson p "$PRICE" '{startsAt:$s, endsAt:$e, price:$p}')" >/dev/null ||
    die "could not add slot $i starting $START"
  say "added a slot $START to $END"
  START="$END"
done

say "done: the board now has $((AVAILABLE + NEEDED)) Available slots for $TODAY"

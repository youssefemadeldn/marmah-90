#!/usr/bin/env bash
# Seeds, on staging and over the API, the state a goal needs and the app cannot
# make by itself. Today that is G-PLAYER-14's "at least one cancelled and one
# expired booking in the past".
#
# Why it cannot be done inside the app: a booking can only be made on a slot that
# is still in the future, so a past booking cannot be created directly. This
# script makes each booking while its slot is still ahead, and then moves that
# slot into the past through the admin API, which is the same edit an admin can
# make on the board. Nothing is deleted and no slot is invented.
#
# The expired half needs a hold that has run out. Staging holds for 45 minutes, so
# the script sets the hold to one minute for the few hundred milliseconds it takes
# to make that hold, then puts the setting back exactly as it found it.
#
# Staging only. It refuses to run against any API URL that is not the staging one,
# it never prints a credential or a token, and it writes nothing into the repo.
#
# Usage:
#   MARMAH_STAGING_ADMIN_EMAIL=... MARMAH_STAGING_ADMIN_PASSWORD=... \
#   scripts/seed-goal-state.sh
#
# It registers the player it seeds for, so no player credential is needed: the
# account is made here, stamped with the run, and handed to the walk through
# $GITHUB_ENV as MARMAH_SEEDED_PLAYER_EMAIL and MARMAH_SEEDED_PLAYER_PASSWORD.
#
# It needs curl and jq, both on the runner already.

set -euo pipefail

API="${STAGING_API_URL:-https://marmah-staging-api.169.58.64.110.sslip.io/api/v1}"
ADMIN_EMAIL="${MARMAH_STAGING_ADMIN_EMAIL:?admin email is not set}"
ADMIN_PASSWORD="${MARMAH_STAGING_ADMIN_PASSWORD:?admin password is not set}"

# --- staging guard -----------------------------------------------------------
case "$API" in
  *marmah-staging-api*) ;;
  *)
    echo "REFUSING TO SEED: '$API' is not the staging API URL" >&2
    exit 1
    ;;
esac
if [ "$API" = "https://marmah-api.169.58.64.110.sslip.io/api/v1" ]; then
  echo "REFUSING TO SEED: that is the production API" >&2
  exit 1
fi

say() { echo "== seed: $*"; }
die() { echo "== seed: FAILED: $*" >&2; exit 1; }

# The slots this seed parks in the past, so a later step can delete them again.
# Nothing used to remove them, and every run parks two, so the days behind the
# board filled up until the seed could not place its own and the run died before
# any walk started (run 48099872991).
PARKED_SLOTS_FILE="${PARKED_SLOTS_FILE:-build/goal-state-parked-slots.txt}"
mkdir -p "$(dirname "$PARKED_SLOTS_FILE")"
: >"$PARKED_SLOTS_FILE"

# The response envelope is {success, data, ...}; a refusal carries a message that
# is safe to print (it is the API's own error code text, never a credential).
post() { # method path token json -> body
  local method="$1" path="$2" token="$3" body="${4:-}"
  local out status
  if [ -n "$body" ]; then
    out=$(curl -sS -X "$method" "$API$path" -H "Authorization: Bearer $token" \
      -H 'Content-Type: application/json' -d "$body" -w '\n%{http_code}')
  else
    out=$(curl -sS -X "$method" "$API$path" -H "Authorization: Bearer $token" -w '\n%{http_code}')
  fi
  status=$(printf '%s' "$out" | tail -n1)
  printf '%s' "$out" | sed '$d' > /tmp/seed-last-body.json
  if [ "${status#2}" = "$status" ]; then
    echo "== seed: $method $path answered $status: $(jq -r '.message // .errorCode // "no message"' /tmp/seed-last-body.json 2>/dev/null || echo '')" >&2
    return 1
  fi
  cat /tmp/seed-last-body.json
}

login() { # email password -> token on stdout
  local body
  body=$(curl -sS -X POST "$API/auth/login" -H 'Content-Type: application/json' \
    -d "$(jq -cn --arg e "$1" --arg p "$2" '{email:$e,password:$p}')")
  printf '%s' "$body" | jq -er '.data.accessToken // empty' ||
    die "the API refused the sign-in ($(printf '%s' "$body" | jq -r '.message // "no message"'))"
}

say "signing in the staging admin"
ADMIN_TOKEN=$(login "$ADMIN_EMAIL" "$ADMIN_PASSWORD")

# --- the account this run's walk signs in as ----------------------------------
# The seeded goal signs in as an account made for this run, not as the account every
# other walk shares. Two runs cannot then fight over one account's booking limit,
# and a run that fails leaves nothing behind on an account another run will use.
say "registering this run's own player account"
STAMP="$(date -u +%Y%m%d%H%M%S)$$"
SEEDED_EMAIL="walk-g-player-14-$STAMP@example.test"
SEEDED_PHONE="+2010${STAMP: -8}"
SEEDED_PASSWORD='Walk-Passw0rd!'
REGISTERED=$(curl -sS -X POST "$API/auth/register" -H 'Content-Type: application/json' \
  -d "$(jq -cn --arg e "$SEEDED_EMAIL" --arg p "$SEEDED_PASSWORD" --arg ph "$SEEDED_PHONE" \
       '{fullName:"Walk G-PLAYER-14", nickname:"walk14", phone:$ph, email:$e, password:$p}')")
PLAYER_TOKEN=$(printf '%s' "$REGISTERED" | jq -er '.data.accessToken // empty') ||
  die "the API refused to register this run's player ($(printf '%s' "$REGISTERED" | jq -r '.message // "no message"'))"
say "this run's player is $SEEDED_EMAIL"
if [ -n "${GITHUB_ENV:-}" ]; then
  {
    printf 'MARMAH_SEEDED_PLAYER_EMAIL=%s\n' "$SEEDED_EMAIL"
    printf 'MARMAH_SEEDED_PLAYER_PASSWORD=%s\n' "$SEEDED_PASSWORD"
  } >> "$GITHUB_ENV"
else
  say "GITHUB_ENV is not set, so the walk will not be handed this account"
fi

# The pitch info needs a signed-in player, so this uses the player's token.
TODAY=$(post GET /pitch "$PLAYER_TOKEN" | jq -er '.data.todayBusinessDate') ||
  die "could not read the pitch's business date"
say "today's business date is $TODAY"

# The whole settings object, kept as it is, so the hold can be put back exactly.
SETTINGS=$(post GET /admin/settings "$ADMIN_TOKEN") || die "could not read the pitch settings"
HOLD_MINUTES=$(printf '%s' "$SETTINGS" | jq -er '.data.holdMinutes')
say "the hold is $HOLD_MINUTES minutes; the expired half needs one minute for a moment"

# Slots whose start is still far enough ahead to book, as id and start time.
# GNU date reads the API's timestamps whatever offset they carry, which a string
# comparison would get wrong.
# How many of the windows behind the board are still free, for a slot of the
# given length. Nothing here writes: it reads the last week's board and counts.
#
# This is the early warning that staging is filling up again: the seed parks two
# slots in the past every run, and the day that number reaches zero the seed
# cannot place its own and the whole run dies before the first walk. Printing it
# on every run means the slide is visible while there is still room to act.
free_past_windows() { # original-start original-end -> "free of tried"
  local origin_epoch dur k day body s e free=0 tried=0 taken=""
  origin_epoch=$(date -u -d "$1" +%s) || { printf 'unknown'; return 0; }
  dur=$(( $(date -u -d "$2" +%s) - origin_epoch ))
  [ "$dur" -gt 0 ] || { printf 'unknown'; return 0; }
  for d in 0 1 2 3 4 5 6; do
    day=$(date -u -d "$TODAY -$d days" +%Y-%m-%d)
    body=$(post GET "/admin/slots?from=$day&to=$day" "$ADMIN_TOKEN" 2>/dev/null) || continue
    while IFS= read -r s; do
      [ -n "$s" ] || continue
      e=$(date -u -d "$s" +%s 2>/dev/null) && taken="$taken$e"$'\n'
    done <<<"$(printf '%s' "$body" | jq -r '.data[].startsAt' 2>/dev/null)"
  done
  for k in $(seq 1 40); do
    tried=$((tried + 1))
    e=$(( origin_epoch - k * dur ))
    printf '%s' "$taken" | grep -qx "$e" || free=$((free + 1))
  done
  printf '%s of %s' "$free" "$tried"
}

future_slots() { # date -> id<TAB>startsAt<TAB>endsAt lines
  local day="$1" horizon body
  horizon=$(( $(date -u +%s) + 300 ))
  body=$(post GET "/admin/slots?from=$day&to=$day" "$ADMIN_TOKEN") || return 1
  printf '%s' "$body" |
    jq -r '.data[] | select(.status == "Available" and (.isClosed == false)) | "\(.id)\t\(.startsAt)\t\(.endsAt)"' |
    while IFS=$'\t' read -r id starts ends; do
      local epoch
      epoch=$(date -u -d "$starts" +%s 2>/dev/null) || continue
      [ "$epoch" -gt "$horizon" ] && printf '%s\t%s\t%s\n' "$id" "$starts" "$ends"
    done
}

# Today's board first, then the next days, because late in the day today may have
# nothing left ahead of us.
CANDIDATES=""
for offset in 0 1 2 3 4 5 6 7; do
  day=$(date -u -d "$TODAY +$offset days" +%Y-%m-%d)
  more=$(future_slots "$day" || true)
  if [ -n "$more" ]; then
    CANDIDATES="${CANDIDATES}${more}"$'\n'
  fi
  if [ "$(printf '%s' "$CANDIDATES" | grep -c . || true)" -ge 2 ]; then
    break
  fi
done
SLOT_CANCELLED=$(printf '%s' "$CANDIDATES" | grep . | sed -n 1p | cut -f1)
SLOT_CANCELLED_START=$(printf '%s' "$CANDIDATES" | grep . | sed -n 1p | cut -f2)
SLOT_CANCELLED_END=$(printf '%s' "$CANDIDATES" | grep . | sed -n 1p | cut -f3)
SLOT_EXPIRED=$(printf '%s' "$CANDIDATES" | grep . | sed -n 2p | cut -f1)
SLOT_EXPIRED_START=$(printf '%s' "$CANDIDATES" | grep . | sed -n 2p | cut -f2)
SLOT_EXPIRED_END=$(printf '%s' "$CANDIDATES" | grep . | sed -n 2p | cut -f3)
[ -n "$SLOT_CANCELLED" ] ||
  die "no slot in the next eight days is Available and starts more than five minutes from now, so there is nothing to book"
[ -n "$SLOT_EXPIRED" ] ||
  die "only one bookable slot in the next eight days; the seed needs two"
say "bookable slots: $(printf '%s' "$CANDIDATES" | grep -c .) found; using the first two"

# --- the cancelled one -------------------------------------------------------
say "player books and confirms the first slot"
BOOKING=$(post POST /bookings "$PLAYER_TOKEN" "$(jq -cn --arg s "$SLOT_CANCELLED" '{slotId:$s}')") ||
  die "the player could not hold a slot (the 3-future-bookings limit or a live hold is the likely reason)"
BOOKING_CANCELLED=$(printf '%s' "$BOOKING" | jq -er '.data.id')
post POST "/bookings/$BOOKING_CANCELLED/confirm" "$PLAYER_TOKEN" >/dev/null || die "the player could not confirm the hold"
say "admin cancels it, which is a real cancellation with the admin as the canceller"
post DELETE "/admin/bookings/$BOOKING_CANCELLED" "$ADMIN_TOKEN" '{"reason":"goal seed"}' >/dev/null ||
  die "the admin could not cancel the booking"

# --- the expired one ---------------------------------------------------------
say "hold set to one minute for the next call only"
RESTORE=$(printf '%s' "$SETTINGS" | jq -c '.data | del(.timeZoneId) | .holdMinutes = 1')
post PUT /admin/settings "$ADMIN_TOKEN" "$RESTORE" >/dev/null || die "could not shorten the hold"
BOOKING=$(post POST /bookings "$PLAYER_TOKEN" "$(jq -cn --arg s "$SLOT_EXPIRED" '{slotId:$s}')") ||
  die "the player could not hold the second slot"
BOOKING_EXPIRED=$(printf '%s' "$BOOKING" | jq -er '.data.id')
RESTORE=$(printf '%s' "$SETTINGS" | jq -c '.data | del(.timeZoneId)')
post PUT /admin/settings "$ADMIN_TOKEN" "$RESTORE" >/dev/null || die "could not put the hold back to $HOLD_MINUTES minutes"
say "hold put back to $HOLD_MINUTES minutes; waiting for the one-minute hold to run out"
sleep 75

# --- both slots moved into the past -----------------------------------------
# The admin may change a slot's time only while it has no active booking, which is
# exactly the state both are in now.
#
# The window a slot lands in has to be free. The board keeps its slots on a grid,
# so the candidates here are whole slot lengths back from where the slot was, which
# stays on that grid. Fixed hour offsets were the first version of this and they
# collided with the slots the previous run had already moved into the past, so a
# second seed run could not place its own.
#
# Forty windows is not enough either: every run parks two slots in the past and
# nothing ever removes them, so the two and a half days behind the slot fill up
# (run 48052313159: all forty were taken). After the near ones the search steps
# much further back, where a window is free because almost nothing is there.
move_to_past() { # slot-id label original-start original-end
  local slot="$1" label="$2" origin_start="$3" origin_end="$4"
  local origin_epoch dur k start_epoch end_epoch start end
  origin_epoch=$(date -u -d "$origin_start" +%s) || die "could not read $origin_start"
  dur=$(( $(date -u -d "$origin_end" +%s) - origin_epoch ))
  [ "$dur" -gt 0 ] || die "the $label slot's own window is not a positive length"
  # Every run parks two slots in the past and the old search only tried 47
  # windows, so the days behind the slot filled up and the seed died before any
  # walk ran. The search now walks back window by window, and the API's own
  # refusal is printed instead of being thrown away, so a refusal for some other
  # reason cannot be read as a collision.
  for k in $(seq 1 600) 1000 2000 4000 8000 16000; do
    start_epoch=$(( origin_epoch - k * dur ))
    end_epoch=$(( start_epoch + dur ))
    [ "$end_epoch" -lt "$(date -u +%s)" ] || continue
    start=$(date -u -d "@$start_epoch" +%Y-%m-%dT%H:%M:%SZ)
    end=$(date -u -d "@$end_epoch" +%Y-%m-%dT%H:%M:%SZ)
    if post PUT "/admin/slots/$slot" "$ADMIN_TOKEN" \
      "$(jq -cn --arg s "$start" --arg e "$end" '{startsAt:$s,endsAt:$e}')" >/dev/null; then
      say "the $label booking's slot is now in the past ($start - $end), $k slot(s) back"
      return 0
    fi
  done
  die "could not move the $label booking's slot into the past: every candidate window in the past was taken or refused; the API's answer is the last line above"
}
say "past windows still free behind the board: $(free_past_windows "$SLOT_CANCELLED_START" "$SLOT_CANCELLED_END") (that number reaching zero is the seed running out of room)"
move_to_past "$SLOT_CANCELLED" cancelled "$SLOT_CANCELLED_START" "$SLOT_CANCELLED_END"
move_to_past "$SLOT_EXPIRED" expired "$SLOT_EXPIRED_START" "$SLOT_EXPIRED_END"

# What this run parked, for the cleanup step at the end of the job: a slot cannot
# be deleted while it still has a booking, so both ids are kept, the booking
# first.
printf '%s %s\n' "$SLOT_CANCELLED" "$BOOKING_CANCELLED" >>"$PARKED_SLOTS_FILE"
printf '%s %s\n' "$SLOT_EXPIRED" "$BOOKING_EXPIRED" >>"$PARKED_SLOTS_FILE"

say "done: booking $BOOKING_CANCELLED is cancelled on a past slot, booking $BOOKING_EXPIRED is a hold that ran out on a past slot"

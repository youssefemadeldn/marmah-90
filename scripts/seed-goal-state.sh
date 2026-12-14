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
# The API applies no booking window when this is null, so 60 is only the bound the
# window search below uses.
BOOKING_WINDOW_DAYS=$(printf '%s' "$SETTINGS" | jq -r '.data.bookingWindowDays // 60')
say "the hold is $HOLD_MINUTES minutes; the expired half needs one minute for a moment"
# Slots whose start is still far enough ahead to book, as id and start time.
# GNU date reads the API's timestamps whatever offset they carry, which a string
# comparison would get wrong.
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

# --- the pair this seed parks, and how the next run finds it again ------------
# The goal needs a booking whose slot is already in the past, and a booking can
# only be made on a slot that is still ahead, so every run parks two slots behind
# the board. A slot cannot be deleted through the API while a booking still points
# at it, so the old version of this file took two fresh slots from the board every
# run and stranded them in the past for good: by run 48052313159 the two and a half
# days behind the board had filled up and the seed could not place its own.
#
# The pair now lives in two fixed parking bays a year behind the board, where the
# generator never puts anything. A run finds the pair the previous run left there,
# lifts it back into a free window ahead, books it again and parks it again, so
# staging carries two stranded rows however many times this runs. The cost is that
# the seed depends on the previous run's pair: if the bays are ever emptied this
# falls back to taking two slots from the board, which is what it did before.
PARK_BAY_CANCELLED="2025-01-01T00:00:00Z"
PARK_BAY_EXPIRED="2025-01-01T01:30:00Z"
PARK_BAY_FROM="2024-12-30"
PARK_BAY_TO="2025-01-02"

bay_slot() { # bay-start -> "id<TAB>startsAt<TAB>endsAt" of the slot sitting there
  local want="$1" body
  body=$(post GET "/admin/slots?from=$PARK_BAY_FROM&to=$PARK_BAY_TO" "$ADMIN_TOKEN") || return 1
  printf '%s' "$body" |
    jq -r --arg w "$want" '.data[] | select(.startsAt == $w) | "\(.id)\t\(.startsAt)\t\(.endsAt)"' |
    head -1
}

# A window of the given length that no slot occupies, more than five minutes ahead
# and inside the booking window, so a lifted pair can be booked again. The search
# starts at midnight rather than on the board's own grid on purpose: the generator
# fills every grid window for the whole booking window, so a grid-aligned search
# would find nothing to lift into. The slot sits at that hour for the two minutes
# between the lift and the park, and the walk only books it.
free_future_window() { # length-in-seconds -> "start end" on stdout
  local dur="$1" now anchor k start end day body cached_day="" cached=""
  now=$(date -u +%s)
  anchor=$(date -u -d "$TODAY 00:00:00" +%s) || return 1
  for k in $(seq 1 2000); do
    start=$(( anchor + k * dur ))
    end=$(( start + dur ))
    [ "$start" -gt $(( now + 300 )) ] || continue
    [ "$start" -le $(( now + (BOOKING_WINDOW_DAYS - 1) * 86400 )) ] || break
    day=$(date -u -d "@$start" +%Y-%m-%d)
    if [ "$day" != "$cached_day" ]; then
      cached_day="$day"
      body=$(post GET "/admin/slots?from=$day&to=$day" "$ADMIN_TOKEN") || return 1
      cached=$(printf '%s' "$body" | jq -r '.data[].startsAt' 2>/dev/null)
    fi
    if ! printf '%s\n' "$cached" | grep -qx "$(date -u -d "@$start" +%Y-%m-%dT%H:%M:%SZ)"; then
      printf '%s %s\n' "$(date -u -d "@$start" +%Y-%m-%dT%H:%M:%SZ)" \
                      "$(date -u -d "@$end" +%Y-%m-%dT%H:%M:%SZ)"
      return 0
    fi
  done
  return 1
}

move_slot() { # slot-id label start end
  local slot="$1" label="$2" start="$3" end="$4"
  post PUT "/admin/slots/$slot" "$ADMIN_TOKEN" \
    "$(jq -cn --arg s "$start" --arg e "$end" '{startsAt:$s,endsAt:$e,isClosed:false}')" >/dev/null ||
    die "could not move the $label slot to $start"
  say "the $label slot is at $start - $end"
}

# Today's board first, then the next days, because late in the day today may have
# nothing left ahead of us.
pick_from_board() { # sets SLOT_CANCELLED/_START/_END and SLOT_EXPIRED/_START/_END
  local offset day more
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
}

PARKED_CANCELLED=$(bay_slot "$PARK_BAY_CANCELLED" || true)
PARKED_EXPIRED=$(bay_slot "$PARK_BAY_EXPIRED" || true)
if [ -n "$PARKED_CANCELLED" ] && [ -n "$PARKED_EXPIRED" ]; then
  say "the previous run's pair is still in its bays, so this run reuses it instead of taking two slots from the board"
  SLOT_CANCELLED=$(printf '%s' "$PARKED_CANCELLED" | cut -f1)
  SLOT_EXPIRED=$(printf '%s' "$PARKED_EXPIRED" | cut -f1)
  SLOT_LENGTH=$(( $(date -u -d "$(printf '%s' "$PARKED_CANCELLED" | cut -f3)" +%s) -
                   $(date -u -d "$(printf '%s' "$PARKED_CANCELLED" | cut -f2)" +%s) ))
  [ "$SLOT_LENGTH" -gt 0 ] || die "the parked slot's own window is not a positive length"
  WINDOW=$(free_future_window "$SLOT_LENGTH") || die "no free window inside the booking window to lift the cancelled slot into"
  SLOT_CANCELLED_START=${WINDOW% *}
  SLOT_CANCELLED_END=${WINDOW#* }
  move_slot "$SLOT_CANCELLED" cancelled "$SLOT_CANCELLED_START" "$SLOT_CANCELLED_END"
  WINDOW=$(free_future_window "$SLOT_LENGTH") || die "no second free window inside the booking window to lift the expired slot into"
  SLOT_EXPIRED_START=${WINDOW% *}
  SLOT_EXPIRED_END=${WINDOW#* }
  move_slot "$SLOT_EXPIRED" expired "$SLOT_EXPIRED_START" "$SLOT_EXPIRED_END"
else
  say "the bays are empty (a first run, or someone cleared them), so this run takes two slots from the board"
  pick_from_board
  SLOT_LENGTH=$(( $(date -u -d "$SLOT_CANCELLED_END" +%s) - $(date -u -d "$SLOT_CANCELLED_START" +%s) ))
fi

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

# --- both slots parked in their bays -----------------------------------------
# The admin may change a slot's time only while it has no active booking, which is
# exactly the state both are in now. Parking goes to a fixed bay rather than to a
# free window behind the board, because the next run has to find this pair again:
# a bay is the only place a later run can look for it without guessing.
park() { # slot-id label bay-start
  local slot="$1" label="$2" bay="$3" end
  end=$(date -u -d "@$(( $(date -u -d "$bay" +%s) + SLOT_LENGTH ))" +%Y-%m-%dT%H:%M:%SZ)
  post PUT "/admin/slots/$slot" "$ADMIN_TOKEN" \
    "$(jq -cn --arg s "$bay" --arg e "$end" '{startsAt:$s,endsAt:$e}')" >/dev/null ||
    die "could not park the $label slot at $bay"
  say "the $label slot is parked at $bay - $end"
}
park "$SLOT_CANCELLED" cancelled "$PARK_BAY_CANCELLED"
park "$SLOT_EXPIRED" expired "$PARK_BAY_EXPIRED"

# What this run parked, for the cleanup step at the end of the job. That step can
# no longer remove them (a slot with a booking cannot be deleted), and with the
# bays it no longer has to: the next run takes the pair out of the bays again.
printf '%s %s\n' "$SLOT_CANCELLED" "$BOOKING_CANCELLED" >>"$PARKED_SLOTS_FILE"
printf '%s %s\n' "$SLOT_EXPIRED" "$BOOKING_EXPIRED" >>"$PARKED_SLOTS_FILE"

say "done: booking $BOOKING_CANCELLED is cancelled on a past slot, booking $BOOKING_EXPIRED is a hold that ran out on a past slot"

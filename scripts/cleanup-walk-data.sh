#!/usr/bin/env bash
# Clears what the walks left on staging: the bookings they made, then the slots they added.
#
# Why it exists. Every walk that confirms a booking leaves it behind - G-MEDIA-04 confirms one on
# purpose and says so in its own header - and nothing cancelled them. By 17 December 2026 the board had
# seven confirmed bookings on today and four on the 18th, all from walk accounts, and G-ADMIN-10 could
# not find an Available slot to book on the day it looked at (runs 50091057214, 50097512503). A day with
# no bookable slot is not a walk problem; it is our own data filling the board.
#
# What it touches, and only this:
#   - bookings whose id a walk printed as "== harness: created booking <id>";
#   - slots whose id a walk printed as "== harness: created slot <id>" (delegated to
#     cleanup-walk-slots.sh, which already did that part).
# A row the harness did not name is never touched, whatever it is. It never deletes an account: the walk
# accounts stay, and this script says how many it left alone so that is visible and not silent.
#
# It runs always and it never fails the run: by the time it runs the walks have been judged, and a
# staging row that outlives one run is not worth a red build.

set -uo pipefail

API="${STAGING_API_URL:?}"
EVIDENCE="${WALK_EVIDENCE_GLOB:-*_app/build/emulator-evidence/*/walk.log}"
ADMIN_EMAIL="${MARMAH_STAGING_ADMIN_EMAIL:-}"
ADMIN_PASSWORD="${MARMAH_STAGING_ADMIN_PASSWORD:-}"

say() { echo "== walk-data cleanup: $*"; }

# shellcheck disable=SC2086  # the glob is meant to expand to several logs
logs=$(cat $EVIDENCE 2>/dev/null)

uuid='[0-9a-f]\{8\}-[0-9a-f]\{4\}-[0-9a-f]\{4\}-[0-9a-f]\{4\}-[0-9a-f]\{12\}'
bookings=$(printf '%s' "$logs" | grep -o "harness: created booking $uuid" | awk '{print $NF}' | sort -u)
slots=$(printf '%s' "$logs" | grep -o "harness: created slot $uuid" | awk '{print $NF}' | sort -u)
accounts=$(printf '%s' "$logs" | grep -o 'walk-[a-z0-9-]*@example\.test' | sort -u)

booking_count=$(printf '%s' "$bookings" | grep -c . || true)
slot_count=$(printf '%s' "$slots" | grep -c . || true)
account_count=$(printf '%s' "$accounts" | grep -c . || true)

say "the walks named $booking_count booking(s), $slot_count slot(s) and $account_count account(s)"

if [ "$booking_count" -eq 0 ] && [ "$slot_count" -eq 0 ]; then
  say "nothing to clear"
  exit 0
fi

if [ -z "$ADMIN_EMAIL" ] || [ -z "$ADMIN_PASSWORD" ]; then
  say "no admin account in the environment, so what the walks left stays behind"
  exit 0
fi

token=$(curl -sS -X POST "$API/auth/login" -H 'Content-Type: application/json' \
  -d "$(jq -cn --arg e "$ADMIN_EMAIL" --arg p "$ADMIN_PASSWORD" '{email:$e,password:$p}')" \
  | jq -er '.data.accessToken // empty') || {
  say "the API refused the admin sign-in, so what the walks left stays behind"
  exit 0
}
if [ -z "$token" ]; then
  say "the admin sign-in returned no token, so what the walks left stays behind"
  exit 0
fi

# Bookings first: a slot that still carries a booking cannot be deleted.
cancelled=0
already_gone=0
booking_kept=0
while read -r booking; do
  [ -n "$booking" ] || continue
  status=$(curl -sS -o /dev/null -w '%{http_code}' -X DELETE "$API/admin/bookings/$booking" \
    -H "Authorization: Bearer $token" -H 'Content-Type: application/json' \
    -d '{"reason":"Walk data cleanup"}' 2>/dev/null || echo "000")
  say "booking $booking: $status"
  case "$status" in
    2*) cancelled=$((cancelled + 1)) ;;
    # Already gone is not the same as cancelled by us, and saying so is the difference between a report
    # someone can trust and one that rounds everything to success.
    404) already_gone=$((already_gone + 1)) ;;
    *) booking_kept=$((booking_kept + 1)) ;;
  esac
done <<<"$bookings"

say "cancelled $cancelled booking(s) the walks made; $already_gone were already gone; $booking_kept left behind (the API's answer is above)"
say "left $account_count walk account(s) alone: this clears bookings and slots, never an account"

# Then the slots, which cleanup-walk-slots.sh already knows how to find and delete.
WALK_EVIDENCE_GLOB="$EVIDENCE" bash "$(dirname "$0")/cleanup-walk-slots.sh"
exit 0

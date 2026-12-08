#!/usr/bin/env bash
# Deletes what the seed parked in the past, so the next run can park its own.
#
# The seed has to put two slots in the past for the past-booking goals, and a slot
# cannot be deleted while it still has a booking. Nothing used to remove either, so
# every run left two past slots behind and the windows behind the board filled up
# until a seed could not place its own and the run died before the first walk
# (run 48099872991: "every candidate window in the past was taken").
#
# This runs at the end of the walk job, always, and it never fails the run: the
# walks have already been judged by the time it runs, and a staging row that
# outlives one run is not worth a red build. It says what it could not remove.

set -uo pipefail

API="${STAGING_API_URL:?}"
PARKED="${PARKED_SLOTS_FILE:-build/goal-state-parked-slots.txt}"
ADMIN_EMAIL="${MARMAH_STAGING_ADMIN_EMAIL:-}"
ADMIN_PASSWORD="${MARMAH_STAGING_ADMIN_PASSWORD:-}"

say() { echo "== cleanup: $*"; }

if [ ! -s "$PARKED" ]; then
  say "nothing parked in this run ($PARKED is empty or missing)"
  exit 0
fi
if [ -z "$ADMIN_EMAIL" ] || [ -z "$ADMIN_PASSWORD" ]; then
  say "no admin account in the environment, so the parked slots stay behind"
  exit 0
fi

login() {
  curl -sS -X POST "$API/auth/login" -H 'Content-Type: application/json' \
    -d "$(jq -cn --arg e "$ADMIN_EMAIL" --arg p "$ADMIN_PASSWORD" '{email:$e,password:$p}')" \
    | jq -er '.data.accessToken // empty'
}

token=$(login) || { say "the API refused the admin sign-in, so the parked slots stay behind"; exit 0; }
[ -n "$token" ] || { say "the admin sign-in returned no token, so the parked slots stay behind"; exit 0; }

delete() { # path -> prints the status
  curl -sS -o /dev/null -w '%{http_code}' -X DELETE "$API$1" \
    -H "Authorization: Bearer $token" 2>/dev/null || echo "000"
}

removed=0
kept=0
while read -r slot booking; do
  [ -n "${slot:-}" ] || continue
  if [ -n "${booking:-}" ] && [ "${booking}" != "-" ]; then
    status=$(delete "/admin/bookings/$booking")
    say "booking $booking: $status"
    case "$status" in
      2*|404) ;;
      *) kept=$((kept + 1)); continue ;;
    esac
  fi
  status=$(delete "/admin/slots/$slot")
  say "slot $slot: $status"
  case "$status" in
    2*|404) removed=$((removed + 1)) ;;
    *) kept=$((kept + 1)) ;;
  esac
done <"$PARKED"

say "removed $removed parked slot(s); $kept left behind (the API's answer is above)"
exit 0

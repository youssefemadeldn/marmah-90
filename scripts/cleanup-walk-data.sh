#!/usr/bin/env bash
# Staging only. Booking candidates and newly registered email addresses come from the current
# harness evidence. The admin API must confirm the exact email and that its user ID equals
# the booking's UserId before cancellation. Slots are handled by the existing ID-only cleanup.
set -uo pipefail

if [ "${STAGING_API_URL:-}" != 'https://marmah-staging-api.169.58.64.110.sslip.io/api/v1' ]; then
  echo '== walk-data cleanup: skipped; API is not the staging endpoint'
  exit 0
fi
API="$STAGING_API_URL"
EVIDENCE="${WALK_EVIDENCE_GLOB:-*_app/build/emulator-evidence/*/walk.log *_app/build/emulator-evidence/*/logcat.txt}"

say() { echo "== walk-data cleanup: $*"; }

# shellcheck disable=SC2086  # the glob is meant to expand to several logs
logs=$(cat $EVIDENCE 2>/dev/null)

uuid='[0-9a-f]\{8\}-[0-9a-f]\{4\}-[0-9a-f]\{4\}-[0-9a-f]\{4\}-[0-9a-f]\{12\}'
bookings=$(printf '%s' "$logs" | grep -o "harness: created booking $uuid" | awk '{print $NF}' | sort -u)
slots=$(printf '%s' "$logs" | grep -o "harness: created slot $uuid" | awk '{print $NF}' | sort -u)
accounts=$(printf '%s' "$logs" | grep -oE 'harness: registered walk account walk-[a-z0-9-]+-[0-9]{13}@example\.test([[:space:]]|$)' | awk '{print $NF}' | sort -u)

booking_count=$(printf '%s' "$bookings" | grep -c . || true)
slot_count=$(printf '%s' "$slots" | grep -c . || true)
account_count=$(printf '%s' "$accounts" | grep -c . || true)

say "the walks named $booking_count booking(s), $slot_count slot(s) and $account_count account(s)"

if [ "$booking_count" -eq 0 ] && [ "$slot_count" -eq 0 ]; then
  say "nothing to clear"
  exit 0
fi

cancelled=0
already_absent=0
skipped=0
failed=0
if [ "$booking_count" -gt 0 ]; then
  token=''
  if [ "$account_count" -gt 0 ] && [ -n "${MARMAH_STAGING_ADMIN_EMAIL:-}" ] && [ -n "${MARMAH_STAGING_ADMIN_PASSWORD:-}" ]; then
    login_body=$(mktemp) || login_body=''
    if [ -n "$login_body" ]; then
      for attempt in 1 2 3; do
        status=$(jq -cn --arg e "$MARMAH_STAGING_ADMIN_EMAIL" --arg p "$MARMAH_STAGING_ADMIN_PASSWORD" '{email:$e,password:$p}' \
          | curl -sS --max-time 20 -o "$login_body" -w '%{http_code}' -H 'Content-Type: application/json' \
            --data-binary @- "$API/auth/login") || status=000
        if [ "$status" = 200 ]; then
          token=$(jq -er '.data.accessToken | select(type == "string" and length > 0)' "$login_body") || token=''
          break
        fi
        say "admin sign-in attempt $attempt: HTTP $status"
        [ "$status" = 429 ] && [ "$attempt" -lt 3 ] || break
        sleep 20
      done
      rm -f "$login_body"
    fi
  fi
  verified_ids=''
  if [ -n "$token" ]; then
    while read -r email; do
      result=$(curl -fsS --max-time 20 -G "$API/admin/users" -H "Authorization: Bearer $token" \
        --data-urlencode "q=$email" --data-urlencode pageSize=25) || continue
      id=$(jq -er --arg email "$email" '[.data[] | select(.email == $email) | .id] | select(length == 1) | .[0] | select(type == "string" and test("^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$"))' <<<"$result") || continue
      verified_ids+="$id"$'\n'
    done <<<"$accounts"
  fi
  while read -r booking; do
    [ -n "$booking" ] || continue
    if [ -z "$verified_ids" ]; then
      say "booking $booking: skipped; no walk account was verified by the API"
      skipped=$((skipped + 1))
      continue
    fi
    detail=$(curl -fsS --max-time 20 "$API/admin/bookings/$booking" -H "Authorization: Bearer $token") || detail=''
    owner=$(jq -er --arg id "$booking" '.data | select(.id == $id and .createdByAdmin == false and (.status == "Confirmed" or .status == "Held")) | .userId | select(type == "string" and length > 0)' <<<"$detail") || owner=''
    if [ -z "$owner" ] || ! grep -Fxq -- "$owner" <<<"$verified_ids"; then
      say "booking $booking: skipped; not active or booking ownership was not verified"
      skipped=$((skipped + 1))
      continue
    fi
    response_file=$(mktemp) || { failed=$((failed + 1)); continue; }
    status=$(curl -sS --max-time 20 -o "$response_file" -w '%{http_code}' -X DELETE "$API/admin/bookings/$booking" \
      -H "Authorization: Bearer $token" -H 'Content-Type: application/json' -d '{"reason":"Walk data cleanup"}') || status=000
    rm -f "$response_file"
    say "verified walk booking $booking: cancellation HTTP $status"
    case "$status" in
      2*) cancelled=$((cancelled + 1)) ;;
      404) already_absent=$((already_absent + 1)) ;;
      *) failed=$((failed + 1)) ;;
    esac
  done <<<"$bookings"
fi
say "cancelled $cancelled booking(s); $already_absent already absent; $skipped skipped; $failed cancellation(s) failed"
say "left $account_count named walk account(s) alone; no account is ever deleted"

# Then the slots, which cleanup-walk-slots.sh already knows how to find and delete.
WALK_EVIDENCE_GLOB="$EVIDENCE" bash "$(dirname "$0")/cleanup-walk-slots.sh"
exit 0
